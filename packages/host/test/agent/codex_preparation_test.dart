import 'dart:async';

import 'package:host/src/agent/codex/codex_preparation.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:process_containment/process_containment.dart'
    show unitPipeQueueLimit;
import 'package:test/test.dart';

import 'support/codex_peer.dart';

void main() {
  late CodexPeer peer;
  late List<(CodexPreparationState, String?)> events;
  const sandbox = {
    'type': 'workspaceWrite',
    'writableRoots': ['/fixture'],
    'networkAccess': false,
  };

  Future<void> prepare({String? executable = '/usr/bin/true'}) =>
      prepareCodexSandbox(
        peer.client,
        cwd: '/fixture',
        sandbox: sandbox,
        resolveExecutable: () async => executable,
        report: (state, reason) => events.add((state, reason)),
      );
  setUp(() {
    peer = CodexPeer();
    events = [];
  });
  tearDown(() => peer.dispose());

  test(
    'one bounded native request does not hold a turn or its interrupt',
    () async {
      final admitted = Completer<Json>();
      peer.onWrite = (request) {
        switch (request['method']) {
          case 'command/exec':
            admitted.complete(request);
          case 'turn/start' || 'turn/interrupt':
            peer.result(request['id']!, {});
        }
      };
      final preparing = prepare();
      final command = await admitted.future;
      expect(command['params'], {
        'command': ['/usr/bin/true'],
        'processId': 'kumiko-prepare',
        'cwd': '/fixture',
        'sandboxPolicy': sandbox,
        'timeoutMs': 120000,
        'outputBytesCap': 4096,
      });
      expect(events, [(CodexPreparationState.running, null)]);
      for (final method in ['turn/start', 'turn/interrupt']) {
        await peer.client.request<void>(method, {}, decodeResult: (_) {});
      }
      expect(events, [(CodexPreparationState.running, null)]);
      peer.result(command['id']!, {'exitCode': 0, 'stdout': '', 'stderr': ''});
      await preparing;
      expect(events, [
        (CodexPreparationState.running, null),
        (CodexPreparationState.done, null),
      ]);
      expect(peer.writes.map((row) => row['method']), [
        'command/exec',
        'turn/start',
        'turn/interrupt',
      ]);
    },
  );

  test('preparation occupies one slot at the 32-request boundary', () async {
    final admitted = Completer<Json>();
    final allWritten = Completer<void>();
    final promptWritten = Completer<void>();
    var pendingWrites = 0;
    peer.onWrite = (request) {
      switch (request['method']) {
        case 'command/exec':
          admitted.complete(request);
        case 'fixture/pending':
          if (++pendingWrites == 31) allWritten.complete();
        case 'turn/start':
          promptWritten.complete();
      }
    };
    final preparing = prepare();
    final command = await admitted.future;
    final rest = Future.wait([
      for (var index = 0; index < 31; index++)
        peer.client.request<void>('fixture/pending', {}, decodeResult: (_) {}),
    ]);
    await allWritten.future;
    final before = peer.writes.length;
    final busy = isA<RpcException>().having(
      (e) => e.reason,
      'reason',
      ErrorCode.busy,
    );
    await expectLater(
      peer.client.request<void>('turn/start', {}, decodeResult: (_) {}),
      throwsA(busy),
    );
    await expectLater(
      () => peer.client.interruptBatch({'root': 'turn'}, [], (_, _) {}),
      throwsA(busy),
    );
    expect(peer.writes, hasLength(before));
    peer.result(command['id']!, {'exitCode': 0});
    await preparing;
    final prompt = peer.client.request<void>(
      'turn/start',
      {},
      decodeResult: (_) {},
    );
    await promptWritten.future;
    for (final request in peer.writes.skip(1)) {
      peer.result(request['id']!, {});
    }
    await rest;
    await prompt;
    expect(peer.writes.last['method'], 'turn/start');
  });

  test('more than eight pending requests skips without a retry', () async {
    final pending = [
      for (var index = 0; index < 9; index++)
        peer.client.request<void>('fixture/pending', {}, decodeResult: (_) {}),
    ];
    final completed = Future.wait(pending);
    await prepare();
    expect(events.single.$1, CodexPreparationState.busy);
    expect(
      peer.writes.map((row) => row['method']),
      everyElement('fixture/pending'),
    );
    for (final row in peer.writes) {
      peer.result(row['id']!, {});
    }
    await completed;
    expect(peer.writes, hasLength(9));
  });

  test(
    'serialized native writer refusal does not install preparation',
    () async {
      peer.blockedWrite = Completer<void>();
      final fill = peer.client.notify('fixture/fill', {
        'text': 'x' * (unitPipeQueueLimit - 100),
      });
      try {
        await prepare();
        expect(events.single.$1, CodexPreparationState.busy);
        expect(peer.writes.single['method'], 'fixture/fill');
      } finally {
        peer.blockedWrite!.complete();
        await fill;
      }
    },
  );

  test(
    'missing verified system executable skips without a native call',
    () async {
      await prepare(executable: null);
      expect(events.single.$1, CodexPreparationState.skipped);
      expect(events.single.$2, contains('system executable'));
      expect(peer.writes, isEmpty);
    },
  );

  for (final (caseName, answer, expected, reason)
      in <(String, Json, CodexPreparationState, String)>[
        (
          'nonzero exit',
          {
            'result': {'exitCode': 1, 'stderr': 'sandbox said no'},
          },
          CodexPreparationState.failed,
          'sandbox said no',
        ),
        (
          'unknown method',
          {
            'error': {'code': -32601, 'message': 'method not found'},
          },
          CodexPreparationState.unsupported,
          'method not found',
        ),
        (
          'malformed result',
          {'result': {}},
          CodexPreparationState.failed,
          'Malformed Codex preparation result',
        ),
        (
          'native refusal',
          {
            'error': {'code': -32600, 'message': 'not permitted'},
          },
          CodexPreparationState.failed,
          'not permitted',
        ),
      ]) {
    test('$caseName reports once without retry', () async {
      peer.onWrite = (row) => peer.send({'id': row['id'], ...answer});
      await prepare();
      expect(events.map((event) => event.$1), [
        CodexPreparationState.running,
        expected,
      ]);
      expect(events.last.$2, contains(reason));
      expect(peer.client.isClosed, isFalse);
      expect(peer.writes, hasLength(1));
    });
  }

  test(
    'transport retirement does not publish late preparation failure',
    () async {
      final admitted = Completer<Json>();
      peer.onWrite = admitted.complete;
      final preparing = prepare();
      await admitted.future;
      await peer.client.close();
      await preparing;
      expect(events, [(CodexPreparationState.running, null)]);
    },
  );

  test('the independent request deadline drops a later answer', () async {
    late void Function() expire;
    final admitted = Completer<Json>();
    peer.onWrite = admitted.complete;
    await runZoned(
      () async {
        final preparing = prepare();
        final command = await admitted.future;
        expire();
        await preparing;
        expect(events.map((event) => event.$1), [
          CodexPreparationState.running,
          CodexPreparationState.notAnswered,
        ]);
        peer.result(command['id']!, {'exitCode': 0});
        await pumpCodex();
        expect(events, hasLength(2));
      },
      zoneSpecification: ZoneSpecification(
        createTimer: (self, delegate, zone, duration, callback) {
          if (duration == const Duration(seconds: 150)) {
            expire = zone.bindCallback(callback);
          }
          return delegate.createTimer(zone, duration, callback);
        },
      ),
    );
  });
}
