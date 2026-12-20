import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:host/src/agent/acp/acp_client.dart';
import 'package:host/src/agent/agent_service.dart';
import 'package:host/src/agent/agent_session.dart';
import 'package:host/src/agent/normalizer.dart';
import 'package:host/src/agent/runtime_driver.dart';
import 'package:host/src/agent/transcript_record.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

import 'support/acp_peer.dart';

class _MemoryPipe implements ByteSink {
  final controller = StreamController<List<int>>();
  @override
  void add(List<int> bytes) => controller.add(Uint8List.fromList(bytes));
  @override
  Future<void> flush() async {}
}

class _BatchClock implements Timer {
  _BatchClock(this._fire);
  void Function()? _fire;

  @override
  bool get isActive => _fire != null;

  @override
  int get tick => 0;

  @override
  void cancel() => _fire = null;

  void fire() {
    final fire = _fire!;
    cancel();
    fire();
  }
}

class _BatchPeer {
  _BatchPeer(
    this.relay,
    this.acp,
    this.session,
    this.desktop,
    this.channel,
    this.timers,
  );
  final AgentEventRelay relay;
  final AcpPeer acp;
  final AgentSession session;
  final Connection desktop;
  final int channel;
  final List<_BatchClock> timers;
  final approvals = <int>[];

  static Future<_BatchPeer> open({String? secret}) async {
    final forward = _MemoryPipe();
    final reverse = _MemoryPipe();
    final desktop = Connection(
      input: reverse.controller.stream,
      output: forward,
    );
    final host = Connection(
      input: forward.controller.stream,
      output: reverse,
      onHello: (_, _) => HelloInfo.ready('batch-test'),
    );
    addTearDown(() {
      desktop.close();
      host.close();
      unawaited(forward.controller.close());
      unawaited(reverse.controller.close());
    });
    await desktop.hello();
    final id = host.reserveChannels(1).ids.single;
    final timers = <_BatchClock>[];
    final relay = AgentEventRelay(
      startBatchTimer: (delay, fire) {
        expect(delay, const Duration(milliseconds: 32));
        final timer = _BatchClock(fire);
        timers.add(timer);
        return timer;
      },
    );
    final acp = AcpPeer();
    late final _BatchPeer peer;
    final session = AgentSession(
      sessionId: 'batch',
      client: acp.client,
      onState: (_) {},
      onPermissionRequested: (_) {
        relay.flushText();
        peer.approvals.add(relay.eventCount);
      },
      onPermissionResolved: (_) {},
      onStopResult: (_) {},
      onTurnEnded: (_) {},
      enqueueEvents: relay.enqueue,
      redact: secret == null
          ? null
          : (text) => text.replaceAll(secret, '<redacted>'),
      secrets: secret == null ? null : () => [secret],
    )..ready(nativeSessionId: 'native');
    peer = _BatchPeer(relay, acp, session, desktop, id, timers);
    relay.attach(host.attachOutbound(id));
    addTearDown(() async {
      session.dispose();
      relay.close();
      await acp.dispose();
    });
    return peer;
  }

  void text(String text, {bool thought = false}) {
    acp.update({
      'sessionUpdate': thought ? 'agent_thought_chunk' : 'agent_message_chunk',
      'content': {'type': 'text', 'text': text},
    });
  }

  Future<List<AgentEvent>> drain() async {
    final count = relay.eventCount;
    final decoder = AgentEventDecoder(allowOmpChildEvents: true);
    final events = <AgentEvent>[];
    final done = Completer<void>();
    final input = desktop.attachInbound(channel).listen((bytes) {
      events.addAll(decoder.add(bytes));
      if (events.length >= count && !done.isCompleted) done.complete();
    });
    try {
      if (count != 0) await done.future;
      decoder.close();
      return events;
    } finally {
      await input.cancel();
    }
  }
}

void _streamingTests() {
  test('Host flushes a combined record at each ordered boundary', () async {
    const secret = 'fixture-secret-for-cross-boundary-output';
    final peer = await _BatchPeer.open(secret: secret);
    peer.session.acceptPrompt('run');
    await pumpAcp();
    final prompt = peer.acp.writes.single['id']!;
    peer.text('a');
    peer.text('b');
    peer.acp.update({
      'sessionUpdate': 'tool_call',
      'toolCallId': 'one',
      'title': 'Read',
    });
    peer.text('c');
    peer.text('d ${secret.substring(0, 10)}');
    peer.acp.permission('approve');
    peer.text(secret.substring(10));
    peer.text('e');
    peer.acp.result(prompt, {'stopReason': 'end_turn'});
    await pumpAcp();
    expect(peer.approvals, [4]);
    final records = await peer.drain();
    expect(records.map((record) => (record.kind, record.text)), [
      (AgentEventKind.user, 'run'),
      (AgentEventKind.agentText, 'ab'),
      (AgentEventKind.tool, null),
      (AgentEventKind.agentText, 'cd '),
      (AgentEventKind.agentText, '<redacted>e'),
      (AgentEventKind.turn, null),
    ]);
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('Attribution, escaped byte limits and loss split batches', () async {
    final peer = await _BatchPeer.open();
    final first = '\u0001' * 1800;
    final second = '😀' * 2000;
    peer.text(first);
    peer.text(second);
    peer.text('thinking ', thought: true);
    await pumpAcp();
    final thinkingDeadline = peer.timers.last;
    peer.text('now', thought: true);
    await pumpAcp();
    expect(peer.timers.where((timer) => timer.isActive), [thinkingDeadline]);
    thinkingDeadline.fire();

    final childText = AgentEvent.text(AgentEventKind.agentText, 'first child');
    final otherText = AgentEvent.text(AgentEventKind.agentText, 'second child');
    await peer.relay.enqueue([
      ...TranscriptRecord.project(
        childText.forOmpChild(rootId: 'root', childKey: 'one'),
      ),
      ...TranscriptRecord.project(
        otherText.forOmpChild(rootId: 'root', childKey: 'two'),
      ),
      ...TranscriptRecord.project(
        AgentEvent.fromJson({
          'kind': 'agentText',
          'text': 'clipped',
          'truncated': true,
        }).forOmpChild(rootId: 'root', childKey: 'two'),
      ),
      ...TranscriptRecord.project(
        otherText.forOmpChild(rootId: 'root', childKey: 'two'),
      ),
      ...encodeAgentEvent(
        otherText.forOmpChild(
          rootId: 'root',
          childKey: 'two',
          viewToken: 'replay',
        ),
      ).map(TranscriptLine.new),
    ]);
    final records = await peer.drain();
    expect(
      records.map(
        (record) => (
          record.kind,
          record.text,
          record.threadId,
          record.viewToken,
          record.truncated,
        ),
      ),
      [
        (AgentEventKind.agentText, first, null, null, false),
        (AgentEventKind.agentText, second, null, null, false),
        (AgentEventKind.thought, 'thinking now', null, null, false),
        (AgentEventKind.agentText, 'first child', 'one', null, false),
        (AgentEventKind.agentText, 'second child', 'two', null, false),
        (AgentEventKind.agentText, 'clipped', 'two', null, true),
        (AgentEventKind.agentText, 'second child', 'two', null, false),
        (AgentEventKind.agentText, 'second child', 'two', 'replay', false),
      ],
    );
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('Sealing counts all admitted text before a scheduled flush', () async {
    final peer = await _BatchPeer.open();
    peer.text('tail ');
    peer.text('text');
    await pumpAcp();
    expect(peer.relay.eventCount, 0);
    peer.relay.seal();
    expect(peer.relay.eventCount, 1);
    expect(peer.timers.where((timer) => timer.isActive), isEmpty);
    expect((await peer.drain()).single.text, 'tail text');
  }, timeout: const Timeout(Duration(minutes: 4)));
}

void main() {
  _streamingTests();

  test('escaped control text pauses at the relay bound without retaining the large-line permit and resumes losslessly', () async {
    final forward = _MemoryPipe();
    final reverse = _MemoryPipe();
    final desktop = Connection(
      input: reverse.controller.stream,
      output: forward,
    );
    final host = Connection(
      input: forward.controller.stream,
      output: reverse,
      onHello: (_, _) => HelloInfo.ready('relay-test'),
    );
    addTearDown(() async {
      await desktop.close();
      await host.close();
      await forward.controller.close();
      await reverse.controller.close();
    });
    await desktop.hello();
    final id = host.reserveChannels(1).ids.single;
    final paused = Completer<void>();
    final relay = AgentEventRelay(
      onPauseChanged: (value) {
        if (value && !paused.isCompleted) paused.complete();
      },
    );
    addTearDown(relay.close);
    relay.attach(host.attachOutbound(id));
    final decoder = AgentEventDecoder();
    var textBytes = 0;
    final delivered = Completer<void>();
    final reading = desktop.attachInbound(id, grantInitial: false).listen((
      bytes,
    ) {
      for (final event in decoder.add(bytes)) {
        expect(event.kind, AgentEventKind.agentText);
        expect(event.text!.runes.every((r) => r == 1), isTrue);
        textBytes += event.text!.length;
        if (textBytes == maxAgentTextChunkBytes && !delivered.isCompleted) {
          delivered.complete();
        }
      }
    });
    addTearDown(reading.cancel);
    final permit = LargeLinePermit();
    final first = AcpPeer(permit: permit);
    final second = AcpPeer(permit: permit);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    final session = AgentSession(
      sessionId: 'relay',
      client: first.client,
      onState: (_) {},
      onPermissionRequested: (_) {},
      onPermissionResolved: (_) {},
      onStopResult: (_) {},
      onTurnEnded: (_) {},
      enqueueEvents: relay.enqueue,
    );
    addTearDown(session.dispose);
    session.ready(nativeSessionId: 'native');
    addChunks(
      first,
      utf8.encode(
        '${jsonEncode({
          'jsonrpc': '2.0',
          'method': 'session/update',
          'params': {
            'sessionId': 'native',
            'update': {
              'sessionUpdate': 'agent_message_chunk',
              'content': {'type': 'text', 'text': '\u0001' * maxAgentTextChunkBytes},
            },
          },
        })}\n',
      ),
    );
    await paused.future;
    expect(relay.isPaused, isTrue);
    expect(
      relay.queuedBytes,
      lessThanOrEqualTo(1024 * 1024 + maxAgentEventBytes + 1),
    );
    expect(textBytes, 0);
    final otherNormalized = Completer<void>();
    second.client.normalizeNotification = (_, params) {
      final value = normalizeAcpUpdate(params['update'] as Json);
      otherNormalized.complete();
      return value;
    };
    addChunks(second, largeUpdate(1100000));
    await otherNormalized.future;
    expect(first.client.isClosed, isFalse);
    desktop.grantInitial(id);
    await delivered.future;
    await pumpAcp();
    expect(relay.queuedBytes, 0);
    expect(relay.isPaused, isFalse);
    decoder.close();
  });

  test('a held relay maps no record until it is released', () async {
    final relay = AgentEventRelay();
    final mapped = <TranscriptRecord>[];
    relay.toDesktop = (record) {
      mapped.add(record);
      return [record];
    };
    // A record before the hold passes, such as the prompt echo.
    await relay.enqueue(TranscriptRecord.project(AgentEvent.notice('echo')));
    expect(mapped, hasLength(1));
    relay.holdForTesting();
    var queued = 0;
    final records = TranscriptRecord.project(AgentEvent.notice('held'))
        .toList();
    final reserved = relay
        .enqueueReserved(
          RuntimeDelivery(records, records.first.bytes, null, null),
        )
        .then((_) => queued++);
    final plain = relay
        .enqueue(TranscriptRecord.project(AgentEvent.notice('plain')))
        .then((_) => queued++);
    await Future<void>.delayed(Duration.zero);
    expect(mapped, hasLength(1));
    expect(queued, 0);
    relay.releaseForTesting();
    await Future.wait([reserved, plain]);
    expect(mapped, hasLength(3));
    relay.close();
  });

  test('a held relay reports records it holds', () async {
    final relay = AgentEventRelay()..holdForTesting();
    var held = false;
    final waiting = relay.waitDeliveryHeldForTesting().then((_) => held = true);
    // A delivery with no records is not the one a test waits for.
    final empty = relay.enqueueReserved(
      RuntimeDelivery(const [], 0, null, null),
    );
    await Future<void>.delayed(Duration.zero);
    expect(held, false);
    final records = TranscriptRecord.project(AgentEvent.notice('held'))
        .toList();
    final full = relay.enqueueReserved(
      RuntimeDelivery(records, records.first.bytes, null, null),
    );
    await waiting;
    expect(relay.eventCount, 0, reason: 'still held, not mapped or queued');
    relay.releaseForTesting();
    await Future.wait([empty, full]);
    expect(relay.eventCount, 1);
    relay.close();
  });

  test('a held relay reports a plain enqueue it holds', () async {
    final relay = AgentEventRelay()..holdForTesting();
    final waiting = relay.waitDeliveryHeldForTesting();
    final enqueued = relay.enqueue(
      TranscriptRecord.project(AgentEvent.notice('held')),
    );
    await waiting;
    expect(relay.eventCount, 0, reason: 'still held, not mapped or queued');
    relay.releaseForTesting();
    await enqueued;
    expect(relay.eventCount, 1);
    relay.close();
  });

  test('closing a held relay releases its waiting records', () async {
    final relay = AgentEventRelay()..holdForTesting();
    final records = TranscriptRecord.project(AgentEvent.notice('held'))
        .toList();
    final enqueued = relay.enqueueReserved(
      RuntimeDelivery(records, records.first.bytes, null, null),
    );
    relay.close();
    await enqueued;
    expect(relay.eventCount, 0);
  });
}
