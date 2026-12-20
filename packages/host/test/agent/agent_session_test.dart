import 'dart:async';
import 'dart:convert';

import 'package:host/src/agent/runtime_driver.dart';

import 'package:host/src/agent/acp/acp_client.dart';
import 'package:host/src/agent/agent_service.dart' show AgentEventRelay;
import 'package:host/src/agent/agent_session.dart';
import 'package:host/src/agent/desktop_ids.dart';
import 'package:host/src/agent/transcript_record.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

import 'support/acp_peer.dart';

class ManualDeadline implements AgentDeadline {
  void Function()? action;
  @override
  void cancel() {
    action = null;
  }

  void fire() {
    final a = action;
    action = null;
    a?.call();
  }
}

void main() {
  late AcpPeer p;
  late AgentSession s;
  late ManualDeadline clock;
  late List<AgentStateParams> states;
  late List<AgentPermissionRequestedParams> requests;
  late List<AgentPermissionResolvedParams> resolved;
  late List<AgentStopResultParams> stops;
  late List<AgentTurnEndedParams> ends;
  late List<AgentEvent> events;
  // The desktop's view of a notification, as the run's id mapping makes it.
  late Json Function(Json) view;
  setUp(() {
    p = AcpPeer();
    clock = ManualDeadline();
    states = [];
    requests = [];
    resolved = [];
    stops = [];
    ends = [];
    events = [];
    view = (params) => params;
    s = AgentSession(
      sessionId: 'host',
      desktopView: (params) => view(params),
      client: p.client,
      onState: states.add,
      onPermissionRequested: requests.add,
      onPermissionResolved: resolved.add,
      onStopResult: stops.add,
      onTurnEnded: ends.add,
      enqueueEvents: (lines) {
        final decoder = AgentEventDecoder();
        for (final line in lines) {
          events.addAll(decoder.add(line.encode()));
        }
        decoder.close();
      },
      deadlineFactory: (duration, callback) {
        expect(duration, const Duration(seconds: 10));
        clock.action = callback;
        return clock;
      },
    );
    s.ready(nativeSessionId: 'native');
  });
  tearDown(() async {
    s.dispose();
    await p.dispose();
  });
  Object getPromptId() =>
      p.writes.lastWhere((w) => w['method'] == 'session/prompt')['id']!;
  Future<void> finish(String reason) async {
    p.result(getPromptId(), {'stopReason': reason});
    await pumpAcp();
  }

  Future<void> saturatePermissionReplies() async {
    await pumpAcp();
    final ids = [for (var i = 0; i < 16; i++) '${'r' * 4090}-$i'];
    final options = <String>[];
    var remaining = 1024 * 1024;
    for (var i = 0; i < ids.length; i++) {
      final emptyReply = {
        'jsonrpc': '2.0',
        'id': ids[i],
        'result': {
          'outcome': {'outcome': 'selected', 'optionId': ''},
        },
      };
      final overhead = utf8.encode('${jsonEncode(emptyReply)}\n').length;
      final option = 'o' * (i < 15 ? 65000 : remaining - overhead);
      options.add(option);
      remaining -= overhead + option.length;
      p.permission(ids[i], optionId: option);
    }
    expect(remaining, 0);
    await pumpAcp();
    p.blockedWrite = Completer<void>();
    for (var i = 0; i < requests.length; i++) {
      s.permissionReply(requests[i].requestId, options[i]);
    }
  }

  test(
    'a held relay passes an empty delivery queued before a record',
    () async {
      final relay = AgentEventRelay()..toDesktop = (record) => [record];
      s.dispose();
      s = AgentSession(
        sessionId: 'host',
        client: p.client,
        onState: states.add,
        onPermissionRequested: requests.add,
        onPermissionResolved: resolved.add,
        onStopResult: stops.add,
        onTurnEnded: ends.add,
        enqueueEvents: relay.enqueue,
        enqueueReserved: relay.enqueueReserved,
      );
      relay.holdForTesting();
      final consume = p.client.consumeNotification!;
      // Both through the session's ordered queue: the empty delivery first.
      final empty = consume(RuntimeDelivery(const [], 0, null, null));
      final records = TranscriptRecord.project(AgentEvent.notice('held'))
          .toList();
      final full = consume(
        RuntimeDelivery(records, records.first.bytes, null, null),
      );
      await relay.waitDeliveryHeldForTesting();
      expect(relay.eventCount, 0, reason: 'still held, not mapped or queued');
      relay.releaseForTesting();
      await Future.wait([Future.value(empty), Future.value(full)]);
      expect(relay.eventCount, 1);
      relay.close();
    },
  );

  test('content-free approval diagnostic measures redacted strings', () async {
    final peer = AcpPeer();
    final local = AgentSession(
      sessionId: 'PRIVATE_SESSION',
      client: peer.client,
      onState: (_) {},
      onPermissionRequested: (_) {},
      onPermissionResolved: (_) {},
      onStopResult: (_) {},
      onTurnEnded: (_) {},
      enqueueEvents: (_) {},
      redact: (text) => text.replaceAll('PRIVATE_SECRET', '<redacted>'),
    );
    addTearDown(() async {
      local.dispose();
      await peer.dispose();
    });
    local.ready(nativeSessionId: 'PRIVATE_NATIVE');
    local.acceptPrompt('fixture');
    final result = local.client.onPermission!(
      RuntimePermission(
        'PRIVATE_REQUEST',
        'PRIVATE_TURN',
        'Command approval',
        'PRIVATE_SECRET',
        [RuntimeChoice('PRIVATE_SECRET${'x' * 300}', {}, 'allow_once')],
        {'decision': 'cancel'},
      ),
    );
    final decoder = AgentEventDecoder();
    final text = (result! as Iterable<TranscriptRecord>)
        .expand((record) => decoder.add(record.encode()))
        .single
        .text!;
    decoder.close();
    const marker = ' [display-v1 ';
    final metrics = jsonDecode(
      text.substring(text.indexOf(marker) + marker.length, text.length - 1),
    ) as Json;
    expect(metrics['previewBytes'], 10);
    expect(metrics['maxNameBytes'], 310);
    expect(text, isNot(contains('PRIVATE_')));
  });
  for (final mode in ['title', 'preview', 'names', 'count', 'encoded']) {
    for (final child in [false, true]) {
      test(
        'content-free approval diagnostic $mode child=$child retains cancellation',
        () async {
          s.acceptPrompt('offline fixture');
          final title = mode == 'title'
              ? 'PRIVATE_TITLE_${'x' * 5000}'
              : mode == 'count'
              ? 'File change approval'
              : mode == 'names'
              ? 'Additional permissions'
              : 'Command approval';
          final preview = mode == 'preview'
              ? 'PRIVATE_PREVIEW_${'p' * 17000}'
              : mode == 'encoded'
              ? '\u0001' * 10750
              : 'PRIVATE_PREVIEW';
          final choices = [
            for (
              var n = 0;
              n <
                  (mode == 'count'
                      ? 17
                      : mode == 'encoded'
                      ? 16
                      : 2);
              n++
            )
              RuntimeChoice(
                mode == 'names' ? 'PRIVATE_NAME_${'q' * 300}' : 'decline',
                {'private': 'PRIVATE_VALUE'},
                'reject_once',
              ),
          ];
          final result = s.client.onPermission!(
            RuntimePermission(
              'PRIVATE_REQUEST',
              'PRIVATE_TURN',
              title,
              preview,
              choices,
              {'decision': 'cancel'},
              threadId: child ? 'PRIVATE_THREAD' : null,
            ),
          );
          final decoder = AgentEventDecoder();
          final text = (result! as Iterable<TranscriptRecord>)
              .expand((record) => decoder.add(record.encode()))
              .single
              .text!;
          decoder.close();
          expect(text, isNot(contains('PRIVATE_')));
          expect(utf8.encode(text).length, lessThan(1024));
          const marker = ' [display-v1 ';
          final start = text.indexOf(marker);
          final metrics = jsonDecode(
            text.substring(start + marker.length, text.length - 1),
          ) as Json;
          expect(metrics['isChild'], child);
          expect(
            metrics['category'],
            mode == 'title'
                ? 'other'
                : mode == 'count'
                ? 'file-change'
                : mode == 'names'
                ? 'additional-permissions'
                : 'command',
          );
          expect(metrics['${mode == 'encoded' ? 'encoded' : mode}Loss'], true);
          expect(metrics['previewBytes'], utf8.encode(preview).length);
          expect(
            metrics['maxNameBytes'],
            utf8.encode(choices.first.label).length,
          );
          expect(metrics['optionCount'], choices.length);
          expect(requests, isEmpty);
          expect(s.pendingPermissionCount, 0);
          await pumpAcp();
          expect(p.writes.last['result'], {'decision': 'cancel'});
        },
      );
    }
  }
  test(
    'prompt acceptance does not await result; running then idle after enqueue',
    () async {
      s.acceptPrompt('hello');
      expect(s.state, AgentState.running);
      expect(p.writes.single['method'], 'session/prompt');
      p.update({
        'sessionUpdate': 'agent_message_chunk',
        'content': {'type': 'text', 'text': 'reply'},
      });
      await finish('end_turn');
      expect(s.state, AgentState.idle);
      expect(events.map((e) => e.kind), [
        AgentEventKind.user,
        AgentEventKind.agentText,
        AgentEventKind.turn,
      ]);
      expect(ends.single.stopReason, 'end_turn');
      expect(
        states.map((e) => e.seq).toList(),
        orderedEquals(List.generate(states.length, (i) => i + 1)),
      );
    },
  );
  test('agent/prompt while running refused turn-running', () {
    s.acceptPrompt('one');
    expect(
      () => s.acceptPrompt('two'),
      throwsA(
        isA<RpcException>().having((e) => e.reason, 'reason', 'turn-running'),
      ),
    );
    expect(p.writes, hasLength(1));
  });
  test('permission request waitingApproval explicit opaque reply and remaining requests', () async {
    s.acceptPrompt('hello');
    p.permission('p1');
    p.permission(2);
    await pumpAcp();
    expect(s.state, AgentState.waitingApproval);
    expect(
      () => s.permissionReply(requests.first.requestId, 'not-offered'),
      throwsA(isA<RpcException>()),
    );
    s.permissionReply(requests.first.requestId, 'opaque/allow');
    expect(s.state, AgentState.waitingApproval);
    s.permissionReply(requests.last.requestId, 'opaque/allow');
    expect(s.state, AgentState.running);
    expect((p.writes.last['result'] as Json)['outcome'], {
      'outcome': 'selected',
      'optionId': 'opaque/allow',
    });
    expect(p.writes.last['id'], 2);
    expect(resolved, hasLength(2));
  });

  test('permission reply queue refusal stays pending and retries after stdin drains', () async {
    s.acceptPrompt('bounded permission replies');
    await pumpAcp();
    final option = 'o' * 65000;
    final nativeIds = [for (var i = 0; i < 16; i++) '${'r' * 4090}-$i'];
    for (final id in nativeIds) {
      p.permission(id, optionId: option);
    }
    await pumpAcp();
    expect(requests, hasLength(16));
    p.blockedWrite = Completer<void>();
    for (final request in requests.take(15)) {
      s.permissionReply(request.requestId, option);
    }
    final last = requests.last.requestId;
    expect(
      () => s.permissionReply(last, option),
      throwsA(
        isA<RpcException>().having((e) => e.reason, 'reason', ErrorCode.busy),
      ),
    );
    await pumpAcp();
    expect(s.pendingPermissionCount, 1);
    expect(
      resolved.map((r) => r.requestId),
      requests.take(15).map((r) => r.requestId),
    );
    expect(s.state, AgentState.waitingApproval);
    expect(s.failure, isNull);
    expect(p.client.isClosed, isFalse);
    p.blockedWrite!.complete();
    p.blockedWrite = null;
    await pumpAcp();
    s.permissionReply(last, option);
    await pumpAcp();
    expect(s.pendingPermissionCount, 0);
    expect(s.state, AgentState.running);
    expect(resolved.last.requestId, last);
    expect(
      resolved.every((r) => r.outcome == AgentPermissionOutcome.selected),
      isTrue,
    );
    final replies = p.writes.where((message) => message.containsKey('result'));
    expect(replies.map((r) => r['id']), nativeIds);
    expect(
      replies.map(
        (r) => ((r['result'] as Json)['outcome'] as Json)['optionId'],
      ),
      everyElement(option),
    );
  });

  test(
    'a native write failure after its prompt result still fails the transport',
    () async {
      p.blockedWrite = Completer<void>();
      s.acceptPrompt('result won the native write acknowledgement race');
      await finish('end_turn');
      expect(s.state, AgentState.idle);
      final failure = StateError('native stdin worker failed after response');
      p.blockedWrite!.completeError(failure);
      p.blockedWrite = null;
      await pumpAcp();
      expect(p.client.isClosed, isTrue);
      expect(s.state, AgentState.failed);
      expect(s.failure, same(failure));
      expect(
        ends,
        hasLength(1),
        reason: 'transport failure is not a second turn result',
      );
    },
  );

  test('an admitted permission reply still fails the session if native writing fails', () async {
    s.acceptPrompt('native write failure');
    await pumpAcp();
    p.permission('native-write-failure');
    await pumpAcp();
    p.blockedWrite = Completer<void>();
    s.permissionReply(requests.single.requestId, 'opaque/allow');
    final failure = StateError('native stdin failed');
    p.blockedWrite!.completeError(failure);
    p.blockedWrite = null;
    await pumpAcp();
    expect(s.state, AgentState.failed);
    expect(s.failure, same(failure));
    expect(resolved.single.outcome, AgentPermissionOutcome.selected);
  });

  test('Stop refuses saturated stdin without resolving choices or failing and retries after drain', () async {
    s.acceptPrompt('saturated Stop');
    await saturatePermissionReplies();
    expect(
      () => s.stop(),
      throwsA(
        isA<RpcException>().having((e) => e.reason, 'reason', ErrorCode.busy),
      ),
    );
    await pumpAcp();
    expect(s.state, AgentState.running);
    expect(s.failure, isNull);
    expect(clock.action, isNull);
    expect(stops, isEmpty);
    p.permission('late-native-permission');
    await pumpAcp();
    final pending = requests.last.requestId;
    expect(s.pendingPermissionCount, 1);
    expect(
      () => s.stop(),
      throwsA(
        isA<RpcException>().having((e) => e.reason, 'reason', ErrorCode.busy),
      ),
    );
    await pumpAcp();
    expect(s.state, AgentState.waitingApproval);
    expect(s.pendingPermissionCount, 1);
    expect(resolved.where((r) => r.requestId == pending), isEmpty);
    expect(s.failure, isNull);
    expect(p.client.isClosed, isFalse);
    p.blockedWrite!.complete();
    p.blockedWrite = null;
    await pumpAcp();
    s.stop();
    await pumpAcp();
    expect(s.state, AgentState.stopping);
    expect(s.pendingPermissionCount, 0);
    expect(resolved.last.requestId, pending);
    expect(resolved.last.outcome, AgentPermissionOutcome.cancelled);
    expect(p.writes[p.writes.length - 2]['id'], 'late-native-permission');
    expect(p.writes.last['method'], 'session/cancel');
    clock.fire();
    expect(stops.single.outcome, AgentStopOutcome.notConfirmed);
    expect(s.state, AgentState.stopping);
    expect(p.client.isClosed, isFalse);
    await finish('cancelled');
    expect(s.state, AgentState.idle);
    expect(stops.last.outcome, AgentStopOutcome.stopped);
    expect(stops.last.late, isTrue);
  });

  test(
    'an admitted Stop still fails on actual native stdin I/O error',
    () async {
      s.acceptPrompt('Stop write failure');
      await pumpAcp();
      p.blockedWrite = Completer<void>();
      s.stop();
      final failure = StateError('native cancel write failed');
      p.blockedWrite!.completeError(failure);
      p.blockedWrite = null;
      await pumpAcp();
      expect(s.state, AgentState.failed);
      expect(s.failure, same(failure));
    },
  );

  test('a permission is sized for the option ids the desktop gets', () async {
    final ids = DesktopIds(() => const []);
    view = (params) => ids.preview(params)! as Json;
    s.acceptPrompt('permission near the bound');
    // Short native ids that each map to a 41-byte stand-in, and a preview
    // of control characters that escapes to fill the whole budget.
    p.send({
      'jsonrpc': '2.0',
      'id': 'wide',
      'method': 'session/request_permission',
      'params': {
        'sessionId': 'native',
        'toolCall': {
          'toolCallId': 'tool',
          'title': 'Execute',
          'content': [
            {
              'type': 'content',
              'content': {'type': 'text', 'text': '\u0001' * (16 * 1024)},
            },
          ],
        },
        'options': [
          for (var i = 0; i < maxPermissionOptions; i++)
            {
              'optionId': 'redacted-$i',
              'name': 'Option $i',
              'kind': 'allow_once',
            },
        ],
      },
    });
    await pumpAcp();
    final sent = requests.single;
    expect(sent.truncated, isTrue);
    final wire = ids.json(sent.toJson())! as Json;
    expect(utf8.encode(jsonEncode(wire)).length, lessThanOrEqualTo(64 * 1024));
    // The desktop decodes it as sent, cutting nothing more.
    expect(AgentPermissionRequestedParams.fromJson(wire).preview, sent.preview);
    // Native ids stay native for the reply.
    expect(sent.options.first.optionId, 'redacted-0');
  });

  test('bounded native permission IDs preserve exact selected and cancelled replies', () async {
    s.acceptPrompt('bounded permission IDs');
    final selectedId = 'x' * 4096;
    final cancelledId = '${'\u0001' * 682}tail';
    p.permission(selectedId);
    p.permission(cancelledId);
    await pumpAcp();
    expect(requests, hasLength(2));
    expect(s.pendingPermissionCount, 2);
    s.permissionReply(requests.first.requestId, 'opaque/allow');
    s.stop();
    await pumpAcp();
    final replies = p.writes
        .where((entry) => entry.containsKey('result'))
        .toList();
    expect(replies.map((entry) => entry['id']), [selectedId, cancelledId]);
    expect(replies.map((entry) => (entry['result'] as Json)['outcome']), [
      {'outcome': 'selected', 'optionId': 'opaque/allow'},
      {'outcome': 'cancelled'},
    ]);
    expect(resolved.map((entry) => entry.outcome), [
      AgentPermissionOutcome.selected,
      AgentPermissionOutcome.cancelled,
    ]);
    expect(s.state, AgentState.stopping);
    expect(p.client.isClosed, isFalse);
    expect(p.writes.last['method'], 'session/cancel');
  });

  for (final entry in {
    'multi-MiB': 'p' * (2 * 1024 * 1024),
    'escaped over budget': '\u0001' * 683,
    'UTF-8 over budget': '界' * 1366,
  }.entries) {
    test(
      '${entry.key} native permission ID fails before publishing or retaining it',
      () async {
        s.acceptPrompt('invalid permission ID');
        p.permission(entry.value);
        await pumpAcp();
        expect(s.state, AgentState.failed);
        expect(s.failure, isA<AcpProtocolException>());
        expect(s.failure.toString(), contains('request id'));
        expect(s.pendingPermissionCount, 0);
        expect(requests, isEmpty);
        expect(resolved, isEmpty);
        expect(
          p.writes.where((message) => message.containsKey('result')),
          isEmpty,
        );
        expect(p.client.largeLineOwned, isFalse);
        expect(p.client.largeLineWaiting, isFalse);
      },
    );
  }

  test(
    'oversized native ID cannot accumulate behind existing pending permissions',
    () async {
      s.acceptPrompt('multiple pending permissions');
      p.permission('first');
      p.permission('second');
      await pumpAcp();
      expect(s.pendingPermissionCount, 2);
      p.permission('p' * (2 * 1024 * 1024));
      await pumpAcp();
      expect(s.state, AgentState.failed);
      expect(requests, hasLength(2));
      expect(s.pendingPermissionCount, 0);
      expect(resolved.map((entry) => entry.outcome), [
        AgentPermissionOutcome.cancelled,
        AgentPermissionOutcome.cancelled,
      ]);
      expect(
        p.writes.where((message) => message.containsKey('result')),
        isEmpty,
      );
      expect(
        () => s.permissionReply(requests.first.requestId, 'opaque/allow'),
        throwsA(
          isA<RpcException>().having(
            (error) => error.reason,
            'reason',
            ErrorCode.unknownRequest,
          ),
        ),
      );
    },
  );
  test('a reply to a resolved request fails unknown-request and writes nothing to the transport', () async {
    s.acceptPrompt('hello');
    p.permission('p');
    await pumpAcp();
    final id = requests.single.requestId;
    s.permissionReply(id, 'opaque/allow');
    final count = p.writes.length;
    expect(
      () => s.permissionReply(id, 'opaque/allow'),
      throwsA(
        isA<RpcException>().having(
          (e) => e.reason,
          'reason',
          'unknown-request',
        ),
      ),
    );
    expect(p.writes, hasLength(count));
  });
  test(
    'Stop writes the cancelled outcome before session/cancel (transport order)',
    () async {
      s.acceptPrompt('hello');
      p.permission('p1');
      p.permission('p2');
      await pumpAcp();
      p.blockedWrite = Completer<void>();
      s.stop();
      expect(s.state, AgentState.stopping);
      expect(p.writes.skip(1).map((e) => e['id'] ?? e['method']), [
        'p1',
        'p2',
        'session/cancel',
      ]);
      expect(
        resolved.map((r) => r.outcome),
        everyElement(AgentPermissionOutcome.cancelled),
      );
      expect(
        () => s.permissionReply(requests.first.requestId, 'opaque/allow'),
        throwsA(isA<RpcException>()),
      );
    },
  );
  for (final reason in [
    'cancelled',
    'end_turn',
    'max_tokens',
    'max_turn_requests',
    'refusal',
  ]) {
    for (final late in [false, true]) {
      test(
        'Stop $reason ${late ? 'after deadline' : 'before deadline'} classifies actual result once',
        () async {
          s.acceptPrompt('hello');
          s.stop();
          s.stop();
          if (late) {
            clock.fire();
            expect(stops.single.outcome, AgentStopOutcome.notConfirmed);
            expect(s.state, AgentState.stopping);
          }
          await finish(reason);
          expect(
            stops.last.outcome,
            reason == 'cancelled'
                ? AgentStopOutcome.stopped
                : AgentStopOutcome.finishedFirst,
          );
          expect(stops.last.late, late);
          expect(stops.last.stopReason, reason);
          expect(s.state, AgentState.idle);
          expect(ends, hasLength(1));
          p.result(getPromptId(), {'stopReason': reason});
          await pumpAcp();
          expect(stops, hasLength(late ? 2 : 1));
        },
      );
    }
  }
  for (final late in [false, true]) {
    test(
      'error answer after Stop yields endedWithError ${late ? 'late' : ''}',
      () async {
        s.acceptPrompt('hello');
        s.stop();
        if (late) clock.fire();
        p.error(getPromptId(), -9876, 'adapter own error');
        await pumpAcp();
        expect(stops.last.outcome, AgentStopOutcome.endedWithError);
        expect(stops.last.message, 'adapter own error');
        expect(stops.last.late, late);
        expect(ends.single.message, 'adapter own error');
        expect(s.state, AgentState.idle);
      },
    );
  }
  test('prompt answered end_turn after Stop yields finishedFirst even before cancel flush', () async {
    s.acceptPrompt('hello');
    p.blockedWrite = Completer<void>();
    s.stop();
    await finish('end_turn');
    expect(stops.single.outcome, AgentStopOutcome.finishedFirst);
  });
  test('stop idle reports notRunning without stdin writes', () {
    s.stop();
    expect(stops.single.outcome, AgentStopOutcome.notRunning);
    expect(p.writes, isEmpty);
  });
  test('stopReason refusal returns to idle', () async {
    s.acceptPrompt('hello');
    await finish('refusal');
    expect(ends.single.stopReason, 'refusal');
    expect(s.state, AgentState.idle);
  });
  test('prompt error returns idle with turnEnded error and preserves unmatched code/message', () async {
    s.acceptPrompt('hello');
    p.error(getPromptId(), -9876, 'synthetic sign-in wording not real auth');
    await pumpAcp();
    expect(s.state, AgentState.idle);
    expect(ends.single.error, 'adapter-error');
    expect(ends.single.message, 'synthetic sign-in wording not real auth');
    final wire = ends.single.toJson();
    expect(wire['nativeCode'], -9876);
    expect(wire['nativeMessage'], 'synthetic sign-in wording not real auth');
    expect(wire['nativeMessageTruncated'], isNot(true));
    expect(events.first.text, 'hello');
  });
  test('observed prompt authentication error returns idle with auth-required and exact native diagnostics', () async {
    s.acceptPrompt('hello');
    p.error(getPromptId(), -32000, 'Authentication required');
    await pumpAcp();
    expect(s.state, AgentState.idle);
    expect(ends.single.error, ErrorCode.authRequired);
    expect(ends.single.message, 'Authentication required');
    expect(ends.single.nativeCode, -32000);
    expect(ends.single.nativeMessage, 'Authentication required');
    expect(ends.single.nativeMessageTruncated, isNot(isTrue));
    expect(s.sessionId, 'host');
    expect(s.nativeSessionId, 'native');
    expect(p.client.isClosed, isFalse);
    s.acceptPrompt('after external sign-in');
    expect(s.state, AgentState.running);
    await finish('end_turn');
    expect(ends, hasLength(2));
    expect(ends.last.error, isNull);
    expect(s.state, AgentState.idle);
  });
  for (final (code, message) in [
    (-32001, 'Authentication required'),
    (-32000, 'Authentication required.'),
  ]) {
    test(
      'prompt authentication near-match $code "$message" stays generic with native diagnostics',
      () async {
        s.acceptPrompt('hello');
        p.error(getPromptId(), code, message);
        await pumpAcp();
        expect(s.state, AgentState.idle);
        expect(ends.single.error, 'adapter-error');
        expect(ends.single.message, message);
        expect(ends.single.nativeCode, code);
        expect(ends.single.nativeMessage, message);
        expect(ends.single.nativeMessageTruncated, isNot(isTrue));
      },
    );
  }
  test('prompt native diagnostics mark UTF-8 truncation rather than claiming an exact error', () async {
    final message = '值' * 2000;
    s.acceptPrompt('hello');
    p.error(getPromptId(), -9876, message);
    await pumpAcp();
    final wire = ends.single.toJson();
    expect(wire['nativeCode'], -9876);
    expect(wire['nativeMessage'], '值' * 1365);
    expect(wire['nativeMessageTruncated'], isTrue);
    expect(ends.single.error, 'adapter-error');
    expect(s.state, AgentState.idle);
  });
  test('observed exit retires choices without writes and drains late requests through EOF', () async {
    s.acceptPrompt('hello');
    p.permission('pending-at-exit');
    await pumpAcp();
    final request = requests.single.requestId;
    final writesBeforeExit = p.writes.length;
    s.observeExit();
    s.observeExit();
    expect(s.state, AgentState.failed);
    expect(s.failure, isA<AcpClosedException>());
    expect(s.pendingPermissionCount, 0);
    expect(resolved.single.requestId, request);
    expect(resolved.single.outcome, AgentPermissionOutcome.cancelled);
    expect(
      () => s.permissionReply(request, 'opaque/allow'),
      throwsA(
        isA<RpcException>().having(
          (error) => error.reason,
          'reason',
          ErrorCode.unknownRequest,
        ),
      ),
    );
    expect(p.writes, hasLength(writesBeforeExit));
    expect(p.client.isClosed, isFalse);
    p.update({
      'sessionUpdate': 'agent_message_chunk',
      'content': {'type': 'text', 'text': 'before late permission'},
    });
    p.permission('late-during-drain');
    p.update({
      'sessionUpdate': 'agent_message_chunk',
      'content': {'type': 'text', 'text': 'after late permission'},
    });
    await pumpAcp();
    expect(p.client.isClosed, isFalse);
    expect(p.writes, hasLength(writesBeforeExit));
    expect(requests, hasLength(1));
    expect(resolved, hasLength(1));
    expect(
      events
          .where((event) => event.kind == AgentEventKind.agentText)
          .map((event) => event.text),
      ['before late permission', 'after late permission'],
    );
    await p.input.close();
    await p.client.done;
    await s.eventsEnqueued;
    expect(s.state, AgentState.failed);
    expect(p.writes, hasLength(writesBeforeExit));
    expect(resolved, hasLength(1));
    expect(ends, isEmpty);
  });

  test(
    'stdout EOF fails an idle session without requiring another prompt',
    () async {
      await p.input.close();
      await p.client.done;
      expect(s.state, AgentState.failed);
      expect(s.failure, isA<AcpClosedException>());
      expect(ends, isEmpty);
      expect(() => s.acceptPrompt('after EOF'), throwsA(isA<RpcException>()));
    },
  );

  test('more than 16 permissions cancels extra and emits notice', () async {
    s.acceptPrompt('hello');
    for (var i = 0; i < 17; i++) {
      p.permission(i);
    }
    await pumpAcp();
    expect(requests, hasLength(16));
    expect(s.pendingPermissionCount, 16);
    expect(p.writes.last['id'], 16);
    expect((p.writes.last['result'] as Json)['outcome'], {
      'outcome': 'cancelled',
    });
    expect(events.last.kind, AgentEventKind.notice);
  });
  test(
    'unrepresentable permission metadata visibly fails without hidden approval',
    () async {
      s.acceptPrompt('hello');
      p.permission('p', optionId: 'x' * 70000);
      await pumpAcp();
      expect(s.state, AgentState.failed);
      expect(s.failure.toString(), contains('permission'));
      expect(p.writes.where((e) => e.containsKey('result')), isEmpty);
    },
  );
  test('close and failure lifecycle prevent late turn transitions', () async {
    s.acceptPrompt('hello');
    p.permission('p');
    await pumpAcp();
    s.beginClosing();
    expect(s.state, AgentState.closing);
    await finish('cancelled');
    expect(s.state, AgentState.closing);
    s.ended();
    expect(s.state, AgentState.ended);
    expect(() => s.acceptPrompt('later'), throwsA(isA<RpcException>()));
  });
  test(
    'starting Continue session normalizes load replay before ready',
    () async {
      s.dispose();
      s = AgentSession(
        sessionId: 'host',
        client: p.client,
        nativeSessionId: 'saved',
        onState: states.add,
        onPermissionRequested: requests.add,
        onPermissionResolved: resolved.add,
        onStopResult: stops.add,
        onTurnEnded: ends.add,
        enqueueEvents: (lines) {
          final decoder = AgentEventDecoder();
          for (final line in lines) {
            events.addAll(decoder.add(line.encode()));
          }
          decoder.close();
        },
      );
      await s.replayStarted();
      p.send({
        'jsonrpc': '2.0',
        'method': 'session/update',
        'params': {
          'sessionId': 'saved',
          'update': {
            'sessionUpdate': 'user_message_chunk',
            'content': {'type': 'text', 'text': 'history'},
          },
        },
      });
      await pumpAcp();
      await s.replayEnded();
      expect(events.map((e) => e.kind), [
        AgentEventKind.replay,
        AgentEventKind.user,
        AgentEventKind.replay,
      ]);
      expect(s.state, AgentState.starting);
      s.ready(nativeSessionId: 'saved');
      expect(s.state, AgentState.idle);
      expect(p.writes, isEmpty);
    },
  );
  test('turnEnded waits for enqueue but not desktop delivery', () async {
    final enqueue = Completer<void>();
    s.dispose();
    s = AgentSession(
      sessionId: 'host',
      client: p.client,
      onState: states.add,
      onPermissionRequested: requests.add,
      onPermissionResolved: resolved.add,
      onStopResult: stops.add,
      onTurnEnded: ends.add,
      enqueueEvents: (_) => enqueue.future,
    );
    s.ready(nativeSessionId: 'native');
    s.acceptPrompt('hello');
    await finish('end_turn');
    expect(ends, isEmpty);
    enqueue.complete();
    await pumpAcp();
    expect(ends, hasLength(1));
    expect(s.state, AgentState.idle);
  });

  test('the session gives its driver the redaction the tool mapping uses', () {
    s.dispose();
    s = AgentSession(
      sessionId: 'host',
      client: p.client,
      transcriptFields: true,
      onState: states.add,
      onPermissionRequested: requests.add,
      onPermissionResolved: resolved.add,
      onStopResult: stops.add,
      onTurnEnded: ends.add,
      redact: (text) => text.replaceAll('SECRET', '<redacted>'),
      enqueueEvents: (_) {},
    );
    expect(s.client.mappingRedact('echo SECRET'), 'echo <redacted>');
  });

  test('run secret in ACP top-level and nested keys is redacted live and in history', () async {
    const secret = 'KUMIKO-RUN-SECRET-1234567890';
    s.dispose();
    AgentSession session(String? saved) => AgentSession(
      sessionId: 'host',
      client: p.client,
      nativeSessionId: saved,
      transcriptFields: true,
      onState: states.add,
      onPermissionRequested: requests.add,
      onPermissionResolved: resolved.add,
      onStopResult: stops.add,
      onTurnEnded: ends.add,
      redact: (text) => text.replaceAll(secret, '<redacted>'),
      secrets: () => const [secret],
      enqueueEvents: (lines) {
        final decoder = AgentEventDecoder();
        for (final line in lines) {
          events.addAll(decoder.add(line.encode()));
        }
        decoder.close();
      },
    );
    Json tool(String id) => {
      'sessionUpdate': 'tool_call',
      'toolCallId': id,
      'title': 'Run',
      'kind': 'execute',
      'status': 'pending',
      'rawInput': {
        secret: 'top-level key',
        'options': {
          secret: true,
          'list': [secret],
        },
        'command': 'echo $secret',
      },
    };
    void expectClean() {
      final tools = events.where((e) => e.kind == AgentEventKind.tool);
      expect(tools, isNotEmpty);
      for (final event in tools) {
        expect(event.input, isNotEmpty);
        for (final entry in event.input!) {
          expect(entry.name, isNot(contains(secret)));
          expect(entry.value, isNot(contains(secret)));
        }
      }
    }

    // History: a Continue replay before ready.
    s = session('saved');
    await s.replayStarted();
    p.send({
      'jsonrpc': '2.0',
      'method': 'session/update',
      'params': {'sessionId': 'saved', 'update': tool('history-call')},
    });
    await pumpAcp();
    await s.replayEnded();
    expectClean();
    s.dispose();
    events.clear();

    // Live.
    s = session(null);
    s.ready(nativeSessionId: 'native');
    s.acceptPrompt('go');
    p.update(tool('live-call'));
    await finish('end_turn');
    expectClean();
  });

  group('ACP tool calls under agent-transcript-v1', () {
    const secret = 'KUMIKO-RUN-SECRET-1234567890';
    var redactions = 0;
    // Every line as the desktop receives it, through the host's id mapping.
    late List<String> raw;
    late DesktopIds ids;
    setUp(() {
      redactions = 0;
      raw = [];
      ids = DesktopIds(() => const [secret]);
      s.dispose();
      s = AgentSession(
        sessionId: 'host',
        client: p.client,
        transcriptFields: true,
        onState: states.add,
        onPermissionRequested: requests.add,
        onPermissionResolved: resolved.add,
        onStopResult: stops.add,
        onTurnEnded: ends.add,
        redact: (text) {
          redactions++;
          return text.replaceAll(secret, '<redacted>');
        },
        secrets: () => const [secret],
        enqueueEvents: (lines) {
          final decoder = AgentEventDecoder();
          for (final line in lines.expand(ids.record)) {
            raw.add(utf8.decode(line.encode()));
            events.addAll(decoder.add(line.encode()));
          }
          decoder.close();
        },
      );
      s.ready(nativeSessionId: 'native');
      s.acceptPrompt('go');
    });

    test('diff counts read the native texts, not the redacted ones', () async {
      // Redaction makes the two sides equal; the edit still changed a line.
      p.update({
        'sessionUpdate': 'tool_call',
        'toolCallId': 'edit',
        'title': 'Edit',
        'kind': 'edit',
        'status': 'completed',
        'content': [
          {
            'type': 'diff',
            'path': 'a',
            'oldText': 'key = $secret\n',
            'newText': 'key = <redacted>\n',
          },
        ],
      });
      await finish('end_turn');
      for (final line in raw) {
        expect(line, isNot(contains(secret)));
      }
      final tool = events.singleWhere((e) => e.kind == AgentEventKind.tool);
      expect(tool.linesAdded, 1);
      expect(tool.linesRemoved, 1);
      expect(tool.diffFormat, AgentDiffFormat.texts);
    });

    test('two terminal ids that redact alike stay two terminals', () async {
      p.update({
        'sessionUpdate': 'tool_call',
        'toolCallId': 'run',
        'title': 'Run',
        'kind': 'execute',
        'status': 'pending',
        'content': [
          {'type': 'terminal', 'terminalId': 'term-$secret'},
          {'type': 'terminal', 'terminalId': 'term-<redacted>'},
        ],
      });
      await finish('end_turn');
      for (final line in raw) {
        expect(line, isNot(contains(secret)));
      }
      final tool = events.singleWhere((e) => e.kind == AgentEventKind.tool);
      final terminals = [for (final item in tool.content) item['terminalId']];
      expect(terminals, hasLength(2));
      expect((terminals.first! as String).startsWith(DesktopIds.prefix), true);
      expect(terminals.last, 'term-<redacted>');
    });

    test('a terminal id over the item bound is omitted, not cut', () async {
      // The secret crosses the 64 KiB item bound: a cut id would keep part
      // of it.
      final id = '${'t' * (64 * 1024 - 40)}$secret';
      p.update({
        'sessionUpdate': 'tool_call',
        'toolCallId': 'run',
        'title': 'Run',
        'kind': 'execute',
        'status': 'pending',
        'content': [
          {'type': 'terminal', 'terminalId': id},
        ],
      });
      await finish('end_turn');
      final fragment = secret.substring(0, secret.length ~/ 2);
      for (final line in raw) {
        expect(line, isNot(contains(fragment)));
      }
      final tool = events.singleWhere((e) => e.kind == AgentEventKind.tool);
      expect(tool.content, isEmpty);
      expect(tool.toJson()['omittedItems'], 1);
    });

    test('two option ids that redact alike stay two options', () async {
      // Both native ids read `allow-<redacted>` after redaction.
      const withSecret = 'allow-$secret';
      const alike = 'allow-<redacted>';
      final mapper = DesktopIds(() => const [secret], remember: true);
      Future<Object?> choose(int index, Object rpcId) async {
        requests.clear();
        p.permission(
          rpcId,
          options: [
            {
              'optionId': withSecret,
              'name': 'Allow $secret',
              'kind': 'allow_once',
            },
            {'optionId': alike, 'name': 'Allow always', 'kind': 'allow_always'},
          ],
        );
        await pumpAcp();
        // As the desktop receives it, then as the host reads the reply.
        final sent = AgentPermissionRequestedParams.fromJson(
          mapper.json(requests.single.toJson())! as Json,
        );
        expect(jsonEncode(sent.toJson()), isNot(contains(secret)));
        expect(sent.options.map((o) => o.optionId).toSet(), hasLength(2));
        final reply = mapper.fromDesktop({
          'sessionId': 'host',
          'requestId': sent.requestId,
          'optionId': sent.options[index].optionId,
        });
        s.permissionReply(
          reply['requestId']! as String,
          reply['optionId']! as String,
        );
        await pumpAcp();
        final answer = p.writes.lastWhere((w) => w['id'] == rpcId);
        return ((answer['result'] as Json)['outcome'] as Json)['optionId'];
      }

      expect(await choose(1, 'second'), alike);
      expect(await choose(0, 'first'), withSecret);
    });

    test('a run secret in a call id reaches no desktop message', () async {
      Json call(String id, {bool update = false, String? status}) => {
        'sessionUpdate': update ? 'tool_call_update' : 'tool_call',
        'toolCallId': id,
        if (!update) 'title': 'Run $secret',
        if (!update) 'kind': 'execute',
        'status': status ?? 'pending',
      };
      p.update(call('call-$secret'));
      p.update(call('other-$secret'));
      p.update(call('call-$secret', update: true, status: 'completed'));
      await finish('end_turn');
      expect(raw, isNotEmpty);
      for (final line in raw) {
        expect(line, isNot(contains(secret)));
      }
      final tools = events.where(
        (e) =>
            e.kind == AgentEventKind.tool ||
            e.kind == AgentEventKind.toolUpdate,
      );
      final ids = [for (final e in tools) e.toolCallId];
      expect(ids, hasLength(3));
      expect(ids.every((id) => id!.startsWith('redacted-')), isTrue);
      // The update attaches to its call; two calls keep two stand-ins.
      expect(ids[2], ids[0]);
      expect(ids[1], isNot(ids[0]));
      expect(tools.first.title, 'Run <redacted>');
    });

    test('a call id without a run secret is sent as it is', () async {
      p.update({
        'sessionUpdate': 'tool_call',
        'toolCallId': 'call-1',
        'title': 'Run',
        'kind': 'execute',
        'status': 'pending',
      });
      await finish('end_turn');
      expect(
        events.singleWhere((e) => e.kind == AgentEventKind.tool).toolCallId,
        'call-1',
      );
    });

    test('raw input is read only within the converter bounds', () async {
      p.update({
        'sessionUpdate': 'tool_call',
        'toolCallId': 'call',
        'title': 'Run',
        'kind': 'execute',
        'status': 'pending',
        'rawInput': {for (var i = 0; i < 2000; i++) 'arg$i': 'value $i'},
      });
      await finish('end_turn');
      final tool = events.singleWhere((e) => e.kind == AgentEventKind.tool);
      expect(tool.inputClipped, isTrue);
      // A recursive pass over the input would redact all 4000 names and
      // values; the converter redacts at most 256 entries.
      expect(redactions, lessThan(2 * 256 + 64));
    });
  });

  group('secret split across streamed text chunks', () {
    const secret = 'abcdefghijklmnopqrstuvwxyz0123456789ABCDEFG';
    setUp(() {
      s.dispose();
      s = AgentSession(
        sessionId: 'host',
        client: p.client,
        onState: states.add,
        onPermissionRequested: requests.add,
        onPermissionResolved: resolved.add,
        onStopResult: stops.add,
        onTurnEnded: ends.add,
        redact: (text) => text.replaceAll(secret, '<redacted>'),
        secrets: () => const [secret],
        enqueueEvents: (lines) {
          final decoder = AgentEventDecoder();
          for (final line in lines) {
            events.addAll(decoder.add(line.encode()));
          }
          decoder.close();
        },
      );
      s.ready(nativeSessionId: 'native');
    });
    void chunk(String kind, String text) => p.update({
      'sessionUpdate': kind,
      'content': {'type': 'text', 'text': text},
    });
    List<(AgentEventKind, String?)> streamed() => [
      for (final e in events)
        if (e.kind != AgentEventKind.user) (e.kind, e.text),
    ];

    test('is redacted once joined', () async {
      s.acceptPrompt('hello');
      chunk('agent_message_chunk', 'key ${secret.substring(0, 20)}');
      chunk('agent_message_chunk', '${secret.substring(20)} done');
      await finish('end_turn');
      final text = streamed()
          .where((e) => e.$1 == AgentEventKind.agentText)
          .map((e) => e.$2)
          .join();
      expect(text, 'key <redacted> done');
    });

    test('a tail of fewer than 4 secret characters is not held', () async {
      s.acceptPrompt('hello');
      chunk('agent_message_chunk', 'see abc');
      chunk('agent_message_chunk', ' and more');
      await finish('end_turn');
      expect(streamed(), [
        (AgentEventKind.agentText, 'see abc'),
        (AgentEventKind.agentText, ' and more'),
        (AgentEventKind.turn, null),
      ]);
    });

    test(
      'a secret begun in a short tail is redacted from the next chunk',
      () async {
        s.acceptPrompt('hello');
        chunk('agent_message_chunk', 'key abc');
        chunk('agent_message_chunk', '${secret.substring(3)} done');
        await finish('end_turn');
        expect(streamed(), [
          (AgentEventKind.agentText, 'key abc'),
          (AgentEventKind.agentText, '<redacted> done'),
          (AgentEventKind.turn, null),
        ]);
      },
    );

    test(
      'a held tail never completed is a cut-off secret and redacted',
      () async {
        s.acceptPrompt('hello');
        chunk('agent_message_chunk', 'key ${secret.substring(0, 30)}');
        await finish('end_turn');
        expect(streamed(), [
          (AgentEventKind.agentText, 'key '),
          (AgentEventKind.agentText, '<redacted>'),
          (AgentEventKind.turn, null),
        ]);
      },
    );

    test('another update releases the held tail first, in order', () async {
      s.acceptPrompt('hello');
      chunk('agent_message_chunk', 'hi abcd');
      chunk('agent_thought_chunk', 'think');
      await finish('end_turn');
      expect(streamed(), [
        (AgentEventKind.agentText, 'hi '),
        (AgentEventKind.agentText, '<redacted>'),
        (AgentEventKind.thought, 'think'),
        (AgentEventKind.turn, null),
      ]);
    });

    test(
      'a Claude informational message is its own notice, never reply text',
      () async {
        s.acceptPrompt('hello');
        chunk('agent_message_chunk', 'hi abcd');
        p.update({
          'sessionUpdate': 'agent_message_chunk',
          'content': {
            'type': 'text',
            'text': '**Notice:** UserPromptSubmit says: recall $secret',
          },
          '_meta': {
            'claudeCode': {'kind': 'informational', 'level': 'notice'},
          },
        });
        chunk('agent_message_chunk', 'Hey.');
        await finish('end_turn');
        expect(streamed(), [
          (AgentEventKind.agentText, 'hi '),
          (AgentEventKind.agentText, '<redacted>'),
          (AgentEventKind.notice, 'UserPromptSubmit says: recall <redacted>'),
          (AgentEventKind.agentText, 'Hey.'),
          (AgentEventKind.turn, null),
        ]);
      },
    );

    test('a secret streamed in three parts is redacted', () async {
      s.acceptPrompt('hello');
      chunk('agent_message_chunk', 'key a');
      chunk('agent_message_chunk', 'b');
      chunk('agent_message_chunk', '${secret.substring(2)} done');
      await finish('end_turn');
      final text = streamed()
          .where((e) => e.$1 == AgentEventKind.agentText)
          .map((e) => e.$2)
          .join();
      expect(text, 'key ab<redacted> done');
    });

    test('a secret streamed one character at a time is redacted', () async {
      s.acceptPrompt('hello');
      chunk('agent_message_chunk', 'key ');
      for (final c in secret.split('')) {
        chunk('agent_message_chunk', c);
      }
      chunk('agent_message_chunk', ' done');
      await finish('end_turn');
      final text = streamed()
          .where((e) => e.$1 == AgentEventKind.agentText)
          .map((e) => e.$2)
          .join();
      expect(text, 'key abc<redacted> done');
      expect(text, isNot(contains(secret.substring(3, 10))));
    });

    test('a held tail continued by ordinary text is released joined', () async {
      s.acceptPrompt('hello');
      chunk('agent_message_chunk', 'abcd');
      chunk('agent_message_chunk', 'ef!');
      await finish('end_turn');
      expect(streamed(), [
        (AgentEventKind.agentText, 'abcdef!'),
        (AgentEventKind.turn, null),
      ]);
    });
  });
}
