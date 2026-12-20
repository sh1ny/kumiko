import 'dart:async';

import 'package:host/src/agent/codex/codex_hooks.dart';
import 'package:host/src/agent/runtime_driver.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

import 'support/codex_peer.dart';

Stream<CodexHookSnapshot> _hooksCaptured(CodexRuntimeDriver driver) {
  final channel = StreamController<CodexHookSnapshot>();
  driver.onHookSnapshot = (snapshot) async => channel.add(snapshot);
  addTearDown(channel.close);
  return channel.stream;
}

Json hookNotification(
  String id, {
  String event = 'sessionStart',
  String? turn,
  String thread = 'root',
  String status = 'running',
  int? duration,
  String? message,
}) => {
  'threadId': thread,
  'turnId': turn,
  'run': {
    'id': id,
    'eventName': event,
    'status': status,
    'startedAt': 1000,
    'durationMs': duration,
    'statusMessage': message,
  },
};

void main() {
  test('driver waits for verified root and the acknowledged turn; later completions retain their group', () async {
    final peer = CodexPeer();
    addTearDown(peer.dispose);
    final driver = CodexRuntimeDriver(
      peer.client,
      '0.179.0',
      permissions: PermissionLevel.fullAccess,
    );
    addTearDown(driver.close);
    var reserved = 0;
    driver.reserveEarly = (bytes) {
      reserved += bytes;
      return true;
    };
    driver.releaseEarly = (bytes) => reserved -= bytes;
    final updates = StreamIterator<CodexHookSnapshot>(_hooksCaptured(driver));
    addTearDown(updates.cancel);
    var turnCount = 0;
    peer.onWrite = (request) {
      switch (request['method']) {
        case 'thread/start':
          peer.event(
            'hook/started',
            hookNotification('not-root', thread: 'child'),
          );
          peer.event(
            'hook/completed',
            hookNotification(
              'session',
              turn: 'ignored',
              status: 'completed',
              duration: 5600,
            ),
          );
          peer.result(request['id']!, {
            'thread': {'id': 'root'},
            'model': 'fixture',
            'modelProvider': 'fixture',
            'cwd': '/fixture',
            'approvalPolicy': 'never',
            'approvalsReviewer': 'user',
            'sandbox': {'type': 'dangerFullAccess'},
          });
        case 'turn/start':
          final n = ++turnCount;
          if (n == 1) {
            peer.event(
              'hook/completed',
              hookNotification(
                'turn-hook',
                event: 'userPromptSubmit',
                turn: 'turn1',
                status: 'completed',
                duration: 15900,
              ),
            );
            peer.event(
              'hook/started',
              hookNotification('runs-after-turn', event: 'stop', turn: 'turn1'),
            );
            peer.event(
              'hook/started',
              hookNotification(
                'wrong-turn',
                event: 'stop',
                turn: 'not-acknowledged',
              ),
            );
          }
          if (n == 2) {
            peer.event(
              'hook/started',
              hookNotification('refused', event: 'stop', turn: 'refused'),
            );
            peer.event(
              'hook/started',
              hookNotification('late-session', turn: 'refused'),
            );
            peer.send({
              'id': request['id'],
              'error': {'code': -32600, 'message': 'turn rejected'},
            });
            return;
          }
          peer.result(request['id']!, {
            'turn': {
              'id': 'turn$n',
              'status': 'inProgress',
              'items': <Object?>[],
            },
          });
        case 'fixture/barrier':
          peer.result(request['id']!, {});
      }
    };
    final rootHook = updates.moveNext();
    await driver.newSession('/fixture');
    expect(await rootHook, isTrue);
    expect(updates.current.runs.single.runId, 'session');
    expect(updates.current.runs.single.durationMs, 5600);
    final earlyTurnHooks = updates.moveNext();
    final turn = driver.prompt('root', 'first');
    expect(await earlyTurnHooks, isTrue);
    expect(updates.current.turnId, 'turn1');
    expect(updates.current.runs.map((r) => r.runId), [
      'runs-after-turn',
      'turn-hook',
    ]);
    expect(reserved, 0);
    peer.event('turn/completed', {
      'threadId': 'root',
      'turn': {'id': 'turn1', 'status': 'completed', 'items': <Object?>[]},
    });
    await turn;

    final late = updates.moveNext();
    peer.event(
      'hook/completed',
      hookNotification(
        'runs-after-turn',
        event: 'stop',
        turn: 'turn1',
        status: 'completed',
        duration: 30,
      ),
    );
    expect(await late, isTrue);
    expect(updates.current.runs.first.runId, 'runs-after-turn');
    expect(updates.current.runs.first.durationMs, 30);

    final cleared = updates.moveNext();
    await expectLater(
      driver.prompt('root', 'refused'),
      throwsA(isA<Exception>()),
    );
    expect(await cleared, isTrue);
    expect(updates.current.runs, isEmpty);
    expect(await updates.moveNext(), isTrue);
    expect(updates.current.group, CodexHookGroup.session);
    expect(updates.current.runs.map((r) => r.runId), [
      'late-session',
      'session',
    ]);
    expect(reserved, 0);
  });

  final lines = CodexHookLines.new;
  CodexHookNotice notice(
    String id, {
    String status = 'running',
    String event = 'sessionStart',
    String? turn,
    int? duration,
    String? message,
  }) => CodexHookNotice.parse(
    status == 'running' ? 'hook/started' : 'hook/completed',
    hookNotification(
      id,
      status: status,
      event: event,
      turn: turn,
      duration: duration,
      message: message,
    ),
  )!;

  test('latest state coalesces; duplicate completion and late Start do not regress', () {
    final hooks = lines();
    hooks.accept(notice('one', turn: 'ignored-first-turn'));
    var snapshot = hooks.take()!;
    expect(snapshot.group, CodexHookGroup.session);
    expect(snapshot.turnId, isNull);
    expect(snapshot.runs.single.status, CodexHookStatus.running);
    hooks.accept(
      notice('one', status: 'failed', duration: 5600, message: 'denied'),
    );
    hooks.accept(notice('one', status: 'completed', duration: 5601));
    hooks.accept(notice('one'));
    hooks.accept(notice('two', status: 'blocked', duration: 15900));
    hooks.accept(notice('two'));
    snapshot = hooks.take()!;
    expect(
      snapshot.runs.map((r) => (r.runId, r.status, r.durationMs, r.message)),
      [
        ('two', CodexHookStatus.blocked, 15900, null),
        ('one', CodexHookStatus.failed, 5600, 'denied'),
      ],
    );
    expect(hooks.take(), isNull);
  });

  test('new turn empties old runs and preserves the session group', () {
    final hooks = lines()..accept(notice('session'));
    expect(hooks.take()!.runs.single.runId, 'session');
    hooks.nextTurn();
    hooks.accept(notice('first', event: 'userPromptSubmit', turn: 'turn1'));
    var snapshot = hooks.take()!;
    expect(snapshot.group, CodexHookGroup.turn);
    expect(snapshot.turnId, 'turn1');
    expect(snapshot.runs.single.runId, 'first');
    hooks.nextTurn();
    snapshot = hooks.take()!;
    expect(snapshot.group, CodexHookGroup.turn);
    expect(snapshot.turnId, 'turn1');
    expect(snapshot.runs, isEmpty);
    expect(hooks.take(), isNull);
  });

  test(
    'running runs first, then newest completed; an evicted run can reappear',
    () {
      final hooks = lines();
      for (var i = 0; i < 33; i++) {
        hooks.accept(notice('$i', status: 'completed'));
      }
      hooks.accept(notice('0'));
      final snapshot = hooks.take()!;
      expect(snapshot.runs.map((r) => r.runId), [
        '0',
        for (var i = 32; i >= 18; i--) '$i',
      ]);
      expect(snapshot.runs.first.status, CodexHookStatus.running);
      expect(snapshot.omitted, 17);
    },
  );

  test('show sixteen running hooks; identity saturation stays bounded', () {
    final hooks = lines();
    for (var i = 0; i < 17; i++) {
      hooks.accept(notice('$i'));
    }
    expect(hooks.take()!.omitted, 1);
    for (var i = 17; i < 270; i++) {
      hooks.accept(notice('$i'));
    }
    hooks.accept(notice('269', status: 'completed'));
    final snapshot = hooks.take()!;
    expect(snapshot.runs.map((r) => r.runId), [
      for (var i = 0; i < 16; i++) '$i',
    ]);
    expect(snapshot.omitted, 240);
    expect(snapshot.saturated, isTrue);
  });

  test(
    'malformed hooks cannot truncate identities or become session hooks',
    () {
      expect(
        CodexHookNotice.parse('hook/started', hookNotification('é' * 129)),
        isNull,
      );
      expect(
        CodexHookNotice.parse('hook/started', hookNotification('', event: '')),
        isNull,
      );
      for (final event in ['stop', 'userPromptSubmit']) {
        expect(
          CodexHookNotice.parse(
            'hook/started',
            hookNotification('id', event: event),
          ),
          isNull,
        );
      }
      final unknown = notice('id', event: 'futureHook', message: 'é' * 1024);
      expect(unknown.line.event, 'other');
      expect(unknown.line.message, 'é' * 512);
    },
  );
}
