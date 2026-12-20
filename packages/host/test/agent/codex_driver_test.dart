import 'dart:async';
import 'dart:convert';

import 'package:host/src/agent/agent_session.dart';
import 'package:host/src/agent/codex/codex_client.dart';
import 'package:host/src/agent/desktop_ids.dart';

import 'package:host/src/agent/runtime_driver.dart';
import 'package:host/src/agent/transcript_fields.dart';
import 'package:host/src/agent/transcript_record.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

import 'support/codex_peer.dart';

void main() {
  late CodexPeer peer;
  late CodexRuntimeDriver driver;
  setUp(() {
    peer = CodexPeer();
    driver = CodexRuntimeDriver(peer.client, '0.166.0');
    peer.onWrite = (m) {
      if (m['method'] == 'thread/start') {
        peer.result(m['id']!, {
          'thread': {'id': 'root'},
          'model': 'fixture',
          'modelProvider': 'fixture',
          'cwd': '/fixture',
          'approvalPolicy': 'untrusted',
          'approvalsReviewer': 'user',
          'sandbox': {},
        });
      }
      if (m['method'] == 'turn/start') {
        peer.result(m['id']!, {
          'turn': {'id': 'turn', 'status': 'inProgress', 'items': <Object?>[]},
        });
      }
    };
    driver.normalizeUpdate = (u) => TranscriptRecord.project(
      u.event ??
          (u.kind == AgentEventKind.notice
              ? AgentEvent.notice(u.text)
              : AgentEvent.text(u.kind, u.text)),
    );
    driver.consumeNotification = (value) async {
      if (value is RuntimeDelivery) {
        value.release();
        value.after?.call();
      } else if (value is Iterable<TranscriptRecord>) {
        value.toList();
      }
    };
  });
  tearDown(() async {
    await driver.close();
    await peer.dispose();
  });
  for (final (level, mode, kind, approval, reviewer) in [
    (PermissionLevel.ask, 'read-only', 'readOnly', 'on-request', 'user'),
    (
      PermissionLevel.acceptEdits,
      'workspace-write',
      'workspaceWrite',
      'on-request',
      'user',
    ),
    (
      PermissionLevel.approveForMe,
      'workspace-write',
      'workspaceWrite',
      'on-request',
      'auto_review',
    ),
    (
      PermissionLevel.fullAccess,
      'danger-full-access',
      'dangerFullAccess',
      'never',
      'user',
    ),
  ]) {
    test(
      'verified Codex Start sends $level before publishing the root',
      () async {
        await driver.close();
        await peer.dispose();
        peer = CodexPeer();
        driver = CodexRuntimeDriver(peer.client, '0.179.0', permissions: level);
        late Json params;
        peer.onWrite = (m) {
          if (m['method'] != 'thread/start') return;
          params = m['params']! as Json;
          peer.result(m['id']!, {
            'thread': {'id': 'root'},
            'model': 'fixture',
            'modelProvider': 'fixture',
            'cwd': '/fixture',
            'approvalPolicy': approval,
            'approvalsReviewer': reviewer == 'auto_review'
                ? 'guardian_subagent'
                : reviewer,
            'sandbox': {
              'type': kind,
              if (mode == 'workspace-write') ...{
                'writableRoots': ['/fixture'],
                'networkAccess': false,
                'excludeTmpdirEnvVar': false,
              },
            },
          });
        };
        String? created;
        expect(
          await driver.newSession('/fixture', onCreated: (id) => created = id),
          'root',
        );
        expect(created, 'root');
        expect(params, {
          'cwd': '/fixture',
          'sandbox': mode,
          'approvalPolicy': approval,
          'approvalsReviewer': reviewer,
          if (mode == 'workspace-write')
            'config': {'sandbox_workspace_write.network_access': false},
        });
        expect(driver.verifiedSettings?.model, 'fixture');
      },
    );
  }

  for (final (key, value) in <(String, Object?)>[
    ('networkAccess', true),
    ('networkAccess', null),
    ('networkAccess', 'false'),
    ('excludeTmpdirEnvVar', true),
    ('writableRoots', ['/different']),
    (
      'writableRoots',
      ['/fixture', '/fixture', '/fixture', '/fixture', '/fixture'],
    ),
    ('type', 'externalSandbox'),
  ]) {
    test(
      'Codex refuses workspace policy $key=$value before creating a session',
      () async {
        await driver.close();
        await peer.dispose();
        peer = CodexPeer();
        driver = CodexRuntimeDriver(
          peer.client,
          '0.179.0',
          permissions: PermissionLevel.acceptEdits,
        );
        peer.onWrite = (m) {
          if (m['method'] != 'thread/start') return;
          final sandbox = <String, Object?>{
            'type': 'workspaceWrite',
            'writableRoots': <String>[],
            'networkAccess': false,
            'excludeTmpdirEnvVar': false,
          };
          if (value == null) {
            sandbox.remove(key);
          } else {
            sandbox[key] = value;
          }
          peer.result(m['id']!, {
            'thread': {'id': 'root'},
            'model': 'fixture',
            'modelProvider': 'fixture',
            'cwd': '/fixture',
            'approvalPolicy': 'on-request',
            'approvalsReviewer': 'user',
            'sandbox': sandbox,
          });
        };
        var created = false;
        await expectLater(
          driver.newSession('/fixture', onCreated: (_) => created = true),
          throwsA(isA<CodexProtocolException>()),
        );
        expect(created, isFalse);
        expect(driver.verifiedSettings, isNull);
      },
    );
  }

  for (final effort in [ReasoningEffort.medium, null]) {
    test(
      'Codex snapshots model and effort, with reported default fallback ($effort)',
      () async {
        await driver.close();
        await peer.dispose();
        peer = CodexPeer();
        driver = CodexRuntimeDriver(
          peer.client,
          '0.179.0',
          permissions: PermissionLevel.fullAccess,
          model: effort == null ? null : 'chosen-model',
          effort: effort,
        );
        driver.consumeNotification = (value) async {
          if (value is RuntimeDelivery) {
            value.release();
            value.after?.call();
          }
        };
        final requests = <Json>[];
        peer.onWrite = (m) {
          final method = m['method'];
          if (method == 'thread/start') {
            requests.add(m);
            peer.result(m['id']!, {
              'thread': {'id': 'root'},
              'model': 'reported-model',
              'modelProvider': 'fixture',
              'cwd': '/fixture',
              'approvalPolicy': 'never',
              'approvalsReviewer': 'user',
              'sandbox': {'type': 'dangerFullAccess'},
              'reasoningEffort': 'minimal',
            });
          } else if (method == 'turn/start') {
            requests.add(m);
            final turn = {
              'id': 'turn-${requests.length}',
              'status': 'inProgress',
              'items': <Object?>[],
            };
            peer.result(m['id']!, {'turn': turn});
            peer.event('turn/completed', {
              'threadId': 'root',
              'turn': {...turn, 'status': 'completed'},
            });
          }
        };
        expect(await driver.newSession('/fixture'), 'root');
        await driver.prompt('root', 'first');
        await driver.prompt('root', 'second');
        final params = requests.map((r) => r['params']! as Json).toList();
        expect(params.first.containsKey('model'), effort != null);
        expect(params.first['model'], effort == null ? null : 'chosen-model');
        expect(params.skip(1).map((p) => p.containsKey('effort')), [
          effort != null,
          effort != null,
        ]);
        expect(params.skip(1).map((p) => p['effort']), [
          effort?.name,
          effort?.name,
        ]);
        expect(driver.verifiedSettings!.model, 'reported-model');
        expect(
          driver.verifiedSettings!.defaultEffort,
          effort == null ? 'minimal' : null,
        );
      },
    );
  }

  for (final (field, reported) in <(String, Object)>[
    ('cwd', '/wrong-folder'),
    ('approvalPolicy', 'never'),
    ('approvalPolicy', {'granular': <String, Object?>{}}),
    ('approvalsReviewer', 'auto_review'),
  ]) {
    test(
      'Codex rejects a mismatched $field before publishing the root',
      () async {
        await driver.close();
        await peer.dispose();
        peer = CodexPeer();
        driver = CodexRuntimeDriver(
          peer.client,
          '0.179.0',
          permissions: PermissionLevel.ask,
        );
        peer.onWrite = (m) {
          if (m['method'] != 'thread/start') return;
          final answer = <String, Object?>{
            'thread': {'id': 'root'},
            'model': 'fixture',
            'modelProvider': 'fixture',
            'cwd': '/fixture',
            'approvalPolicy': 'on-request',
            'approvalsReviewer': 'user',
            'sandbox': {'type': 'readOnly'},
          };
          answer[field] = reported;
          peer.result(m['id']!, answer);
        };
        var created = false;
        await expectLater(
          driver.newSession('/fixture', onCreated: (_) => created = true),
          throwsA(
            isA<CodexProtocolException>().having(
              (error) => error.toString(),
              'reason',
              allOf(contains(field), contains(reported.toString())),
            ),
          ),
        );
        expect(created, isFalse);
      },
    );
  }

  for (final other in [false, true]) {
    test('a parentless thread/started before the thread/start response is '
        'classified once the root is known other=$other', () async {
      peer.onWrite = (m) {
        if (m['method'] == 'thread/start') {
          peer.event('thread/started', {
            'thread': {
              'id': other ? 'stranger' : 'root',
              'status': {'type': 'idle'},
            },
          });
          peer.result(m['id']!, {
            'thread': {'id': 'root'},
            'model': 'fixture',
            'modelProvider': 'fixture',
            'cwd': '/fixture',
            'approvalPolicy': 'untrusted',
            'approvalsReviewer': 'user',
            'sandbox': <String, Object?>{},
          });
        }
      };
      expect(await driver.newSession('/fixture'), 'root');
      for (var i = 0; i < 5; i++) {
        await pumpCodex();
      }
      expect(driver.delegated.incomplete, other);
    });
  }
  test('a root notification held before the thread/start response is '
      'reclassified once the root is known', () async {
    var reserved = 0;
    driver.reserveEarly = (bytes) {
      reserved += bytes;
      return true;
    };
    driver.releaseEarly = (bytes) => reserved -= bytes;
    peer.onWrite = (m) {
      if (m['method'] == 'thread/start') {
        peer.event('thread/status/changed', {
          'threadId': 'root',
          'status': {'type': 'idle'},
        });
        peer.result(m['id']!, {
          'thread': {'id': 'root'},
          'model': 'fixture',
          'modelProvider': 'fixture',
          'cwd': '/fixture',
          'approvalPolicy': 'untrusted',
          'approvalsReviewer': 'user',
          'sandbox': <String, Object?>{},
        });
      }
    };
    expect(await driver.newSession('/fixture'), 'root');
    for (var i = 0; i < 5; i++) {
      await pumpCodex();
    }
    expect(driver.delegated.incomplete, isFalse);
    expect(reserved, 0);
  });
  test('history relationship transfers pending attribution reservation exactly once', () async {
    await driver.newSession('/fixture');
    var reserved = 0, reads = 0;
    driver.reserveEarly = (bytes) {
      reserved += bytes;
      return true;
    };
    driver.releaseEarly = (bytes) => reserved -= bytes;
    driver.normalizeUpdate = (u) =>
        TranscriptRecord.project(u.event ?? AgentEvent.notice(u.text));
    final entered = Completer<RuntimeDelivery>(), release = Completer<void>();
    driver.consumeNotification = (value) async {
      if (value is RuntimeDelivery) {
        entered.complete(value);
        await release.future;
        value.release();
      }
    };
    peer.onWrite = (request) {
      if (request['method'] == 'thread/read') {
        peer.result(request['id']!, {
          'thread': {
            'id': 'root',
            'historyMode': 'legacy',
            'status': {'type': reads++ == 0 ? 'notLoaded' : 'idle'},
          },
        });
      } else if (request['method'] == 'thread/resume') {
        peer.event('item/agentMessage/delta', {
          'threadId': 'child',
          'turnId': 'ct',
          'itemId': 'ci',
          'delta': 'held historical child',
        });
        peer.result(request['id']!, {
          'thread': {
            'id': 'root',
            'historyMode': 'legacy',
            'status': {'type': 'idle'},
            'turns': [
              {
                'id': 'old',
                'status': 'completed',
                'items': [
                  {
                    'id': 'spawn',
                    'type': 'collabAgentToolCall',
                    'tool': 'spawnAgent',
                    'senderThreadId': 'root',
                    'receiverThreadIds': ['child'],
                    'agentsStates': {
                      'child': {'status': 'completed', 'message': null},
                    },
                  },
                ],
              },
            ],
          },
        });
      }
    };
    final loading = driver.loadSession('root', '/fixture');
    final delivery = await entered.future;
    try {
      expect(
        reserved,
        delivery.bytes,
        reason: 'existing held attribution charge transfers into this delivery',
      );
    } finally {
      release.complete();
      await loading;
    }
    expect(
      reserved,
      0,
      reason:
          'replay must release without waiting for another native notification',
    );
  });
  test(
    'a buffered terminal reports its turn end to Stop aggregation',
    () async {
      await driver.newSession('/fixture');
      driver.reserveEarly = (_) => true;
      driver.releaseEarly = (_) {};
      final ended = <(String, String, RuntimeTurnResult)>[];
      driver.onNativeTurnEnded = (thread, turn, result) =>
          ended.add((thread, turn, result));
      final entered = Completer<RuntimeDelivery>(), release = Completer<void>();
      driver.consumeNotification = (value) async {
        if (value is RuntimeDelivery) {
          entered.complete(value);
          await release.future;
          value.release();
          value.after?.call();
        }
      };
      peer.onWrite = (m) {
        if (m['method'] == 'turn/start') {
          peer.event('turn/completed', {
            'threadId': 'root',
            'turn': {
              'id': 'turn',
              'status': 'completed',
              'items': <Object?>[],
              'error': null,
            },
          });
          peer.result(m['id']!, {
            'turn': {
              'id': 'turn',
              'status': 'inProgress',
              'items': <Object?>[],
            },
          });
        }
      };
      final turn = driver.prompt('root', 'hello');
      await entered.future;
      // Stop may be admitted here, after the turn identity is published and
      // before buffered delivery drains.
      expect(ended, isEmpty);
      release.complete();
      final result = await turn;
      expect(ended, hasLength(1));
      expect(ended.single.$1, 'root');
      expect(ended.single.$2, 'turn');
      expect(identical(ended.single.$3, result), isTrue);
    },
  );
  test(
    'Stop during a held buffered delivery settles from the known terminal',
    () async {
      await driver.newSession('/fixture');
      driver.reserveEarly = (_) => true;
      driver.releaseEarly = (_) {};
      final ended = <(String, String, RuntimeTurnResult)>[];
      driver.onNativeTurnEnded = (thread, turn, result) =>
          ended.add((thread, turn, result));
      final entered = Completer<RuntimeDelivery>(), release = Completer<void>();
      driver.consumeNotification = (value) async {
        if (value is RuntimeDelivery) {
          entered.complete(value);
          await release.future;
          value.release();
          value.after?.call();
        }
      };
      final writes = <Json>[];
      peer.onWrite = (m) {
        writes.add(m);
        if (m['method'] == 'turn/start') {
          peer.event('turn/completed', {
            'threadId': 'root',
            'turn': {
              'id': 'turn',
              'status': 'completed',
              'items': <Object?>[],
              'error': null,
            },
          });
          peer.result(m['id']!, {
            'turn': {
              'id': 'turn',
              'status': 'inProgress',
              'items': <Object?>[],
            },
          });
        }
      };
      final turn = driver.prompt('root', 'hello');
      await entered.future;
      // The transcript delivery is held (no desktop credit); Stop still
      // addresses the root turn and learns its known end without waiting.
      expect(driver.activeNativeTurns, {'root': 'turn'});
      await driver.cancelWithPermissions('root', const []);
      await pumpCodex();
      expect(ended, hasLength(1));
      expect(ended.single.$1, 'root');
      expect(ended.single.$2, 'turn');
      expect(
        writes.where((m) => m['method'] == 'turn/interrupt'),
        isEmpty,
        reason: 'an ended turn is not interrupted natively',
      );
      release.complete();
      final result = await turn;
      expect(identical(ended.first.$3, result), isTrue);
    },
  );
  test(
    'a staged early request retired before the response is never published',
    () async {
      await driver.newSession('/fixture');
      var reserved = 0;
      driver.reserveEarly = (bytes) {
        reserved += bytes;
        return true;
      };
      driver.releaseEarly = (bytes) => reserved -= bytes;
      final published = <RuntimePermission>[];
      driver.onPermission = (p) {
        published.add(p);
        return null;
      };
      final writes = <Json>[];
      peer.onWrite = (m) {
        writes.add(m);
        if (m['method'] == 'turn/start') {
          peer.send({
            'id': 'early-approval',
            'method': 'item/commandExecution/requestApproval',
            'params': {
              'threadId': 'root',
              'turnId': 'turn',
              'itemId': 'cmd',
              'startedAtMs': 1,
              'command': 'echo early',
              'availableDecisions': ['accept', 'cancel'],
            },
          });
          peer.event('serverRequest/resolved', {
            'threadId': 'root',
            'requestId': 'early-approval',
          });
          peer.event('turn/completed', {
            'threadId': 'root',
            'turn': {
              'id': 'turn',
              'status': 'completed',
              'items': <Object?>[],
              'error': null,
            },
          });
          peer.result(m['id']!, {
            'turn': {
              'id': 'turn',
              'status': 'inProgress',
              'items': <Object?>[],
            },
          });
        }
      };
      await driver.prompt('root', 'hello');
      expect(published, isEmpty);
      expect(writes.where((m) => m['id'] == 'early-approval'), isEmpty);
      expect(reserved, 0);
    },
  );
  test(
    'a staged early request whose turn already completed is never offered',
    () async {
      await driver.newSession('/fixture');
      driver.reserveEarly = (_) => true;
      final published = <RuntimePermission>[];
      driver.onPermission = (p) {
        published.add(p);
        return null;
      };
      final writes = <Json>[];
      peer.onWrite = (m) {
        writes.add(m);
        if (m['method'] == 'turn/start') {
          peer.send({
            'id': 'early-approval',
            'method': 'item/commandExecution/requestApproval',
            'params': {
              'threadId': 'root',
              'turnId': 'turn',
              'itemId': 'cmd',
              'startedAtMs': 1,
              'command': 'echo early',
              'availableDecisions': ['accept', 'cancel'],
            },
          });
          peer.event('turn/completed', {
            'threadId': 'root',
            'turn': {
              'id': 'turn',
              'status': 'completed',
              'items': <Object?>[],
              'error': null,
            },
          });
          peer.result(m['id']!, {
            'turn': {
              'id': 'turn',
              'status': 'inProgress',
              'items': <Object?>[],
            },
          });
        }
      };
      await driver.prompt('root', 'hello');
      expect(published, isEmpty);
      for (var i = 0; i < 5; i++) {
        await pumpCodex();
      }
      expect(
        writes.where((m) => m['id'] == 'early-approval').single['result'],
        {'decision': 'cancel'},
      );
    },
  );
  for (final retired in [true, false]) {
    test(
      retired
          ? 'Codex cancels an early approval if its turn retires before admission'
          : 'Codex does not enqueue an early approval beyond its reserved credit',
      () async {
        await driver.newSession('/fixture');
        var reserved = 0;
        driver.reserveEarly = (bytes) {
          reserved += bytes;
          return true;
        };
        driver.releaseEarly = (bytes) => reserved -= bytes;
        final visible = <TranscriptRecord>[];
        final replies = <Json>[];
        final admitted = Completer<void>();
        final barrier = Completer<void>();
        driver.onPermission = (_) =>
            TranscriptRecord.project(AgentEvent.notice('overflow' * 1024));
        final terminal = {
          'threadId': 'root',
          'turn': {'id': 'turn', 'status': 'completed', 'items': <Object?>[]},
        };
        driver.consumeNotification = (value) async {
          if (value is! RuntimeDelivery) return;
          if (retired) {
            // Correlation and relay admission are separate; retire the turn
            // after taking the reserved delivery but before admitting it.
            await peer.client.normalizeNotification!(
              'turn/completed',
              terminal,
            );
          }
          value.release();
          for (final record in value.admitRecords()) {
            visible.add(record);
          }
          value.after?.call();
          if (retired) admitted.complete();
        };
        peer.onWrite = (m) {
          if (m['method'] == 'turn/start') {
            peer.event('item/agentMessage/delta', {
              'threadId': 'root',
              'turnId': 'turn',
              'itemId': 'message',
              'delta': 'retained prefix',
            });
            peer.send({
              'id': 'early-approval',
              'method': 'item/commandExecution/requestApproval',
              'params': {
                'threadId': 'root',
                'turnId': 'turn',
                'itemId': 'cmd',
                'startedAtMs': 1,
                'command': 'echo early',
                'availableDecisions': ['accept', 'cancel'],
              },
            });
            peer.result(m['id']!, {
              'turn': {
                'id': 'turn',
                'status': 'inProgress',
                'items': <Object?>[],
              },
            });
          } else if (m['id'] == 'early-approval') {
            replies.add(m);
          } else if (m['id'] == 'admission-barrier') {
            barrier.complete();
          }
        };

        final turn = driver.prompt('root', 'hello');
        if (retired) {
          await turn;
          await admitted.future;
          await peer.client.reply('admission-barrier', {});
          await barrier.future;
          expect(replies.map((m) => m['result']), [
            {'decision': 'cancel'},
          ]);
        } else {
          await expectLater(
            turn,
            throwsA(
              isA<CodexProtocolException>().having(
                (e) => e.message,
                'message',
                contains('early approval exceeds reserved credit'),
              ),
            ),
          );
        }
        expect(reserved, 0);
        expect(visible.map((record) => utf8.decode(record.encode())), [
          contains('retained prefix'),
        ]);
      },
      timeout: const Timeout(Duration(minutes: 4)),
    );
  }
  group('a question near the control bound', () {
    // A stand-in-prefixed native turn id becomes a 41-byte stand-in.
    const turn = 'redacted-x';
    String padding() {
      // The host's envelope for the question, as the session builds it,
      // 15 bytes under the bound: the stand-in adds 31.
      int size(String text) => utf8
          .encode(
            jsonEncode(
              AgentQuestionRequestedParams(
                sessionId: 'session',
                seq: 1,
                runId: 'run',
                requestId: 'run:question-1',
                turnId: turn,
                rootThreadId: 'root',
                threadId: 'root',
                questions: [
                  AgentQuestion(
                    id: 'question-0',
                    header: 'H',
                    text: text,
                    secret: false,
                    allowOther: false,
                    options: const [
                      AgentQuestionOption(id: 'option-0', label: 'One'),
                    ],
                  ),
                ],
              ).toJson(),
            ),
          )
          .length;
      return 'q' * (64 * 1024 - 15 - size(''));
    }

    Future<(bool, Object?)> ask(Json Function(Json)? view) async {
      await driver.newSession('/fixture');
      final asked = Completer<bool>();
      final reply = Completer<Object?>();
      final session = AgentSession(
        sessionId: 'session',
        driver: driver,
        runId: 'run',
        onState: (_) {},
        onPermissionRequested: (_) {},
        onPermissionResolved: (_) {},
        onStopResult: (_) {},
        onTurnEnded: (_) {
          if (!asked.isCompleted) asked.complete(false);
        },
        onQuestionRequested: (_) => asked.complete(true),
        desktopView: view ?? (params) => params,
        enqueueEvents: (_) {},
      )..ready(nativeSessionId: 'root');
      addTearDown(session.dispose);
      peer.onWrite = (m) {
        if (m['method'] == 'turn/start') {
          peer.result(m['id']!, {
            'turn': {'id': turn, 'status': 'inProgress', 'items': <Object?>[]},
          });
          peer.send({
            'id': 'question',
            'method': 'item/tool/requestUserInput',
            'params': {
              'threadId': 'root',
              'turnId': turn,
              'itemId': 'q',
              'isBlocking': true,
              'questions': [
                {
                  'id': 'choice',
                  'header': 'H',
                  'question': padding(),
                  'options': [
                    {'label': 'One'},
                  ],
                },
              ],
            },
          });
        } else if (m['id'] == 'question') {
          reply.complete(m['result']);
          peer.event('turn/completed', {
            'threadId': 'root',
            'turn': {'id': turn, 'status': 'completed', 'items': <Object?>[]},
          });
        }
      };
      session.acceptPrompt('run');
      final offered = await asked.future;
      return (offered, offered ? null : await reply.future);
    }

    test('fits before the id mapping', () async {
      final (offered, _) = await ask(null);
      expect(offered, true);
    }, timeout: const Timeout(Duration(minutes: 4)));

    test('is refused when the mapped envelope exceeds it', () async {
      final ids = DesktopIds(() => const [], remember: true);
      final (offered, reply) = await ask(
        (params) => ids.preview(params)! as Json,
      );
      expect(offered, false);
      expect(reply, {'answers': <String, Object?>{}});
      // A preview keeps no stand-in for a desktop reply.
      expect(ids.fromDesktopId(ids.toDesktop(turn)), ids.toDesktop(turn));
    }, timeout: const Timeout(Duration(minutes: 4)));
  });

  test(
    'Codex publishes an early approval between its reserved text records',
    () async {
      await driver.newSession('/fixture');
      final seen = <String>[];
      final offered = Completer<AgentPermissionRequestedParams>();
      final finished = Completer<void>();
      final emit = AgentEventDecoder();
      final session = AgentSession(
        sessionId: 'session',
        driver: driver,
        runId: 'run',
        onState: (_) {},
        onPermissionRequested: (request) {
          seen.add('permission');
          offered.complete(request);
        },
        onPermissionResolved: (_) {},
        onStopResult: (_) {},
        onTurnEnded: (_) => finished.complete(),
        enqueueEvents: (records) {
          for (final record in records) {
            for (final event in emit.add(record.encode())) {
              if (event.kind == AgentEventKind.agentText) seen.add(event.text!);
            }
          }
        },
      )..ready(nativeSessionId: 'root');
      addTearDown(session.dispose);
      addTearDown(emit.close);
      void text(String delta) => peer.event('item/agentMessage/delta', {
        'threadId': 'root',
        'turnId': 'turn',
        'itemId': 'message',
        'delta': delta,
      });
      peer.onWrite = (m) {
        if (m['method'] == 'turn/start') {
          text('before');
          peer.send({
            'id': 'early-approval',
            'method': 'item/commandExecution/requestApproval',
            'params': {
              'threadId': 'root',
              'turnId': 'turn',
              'itemId': 'cmd',
              'startedAtMs': 1,
              'command': 'echo early',
              'availableDecisions': ['accept', 'cancel'],
            },
          });
          text('after');
          peer.result(m['id']!, {
            'turn': {
              'id': 'turn',
              'status': 'inProgress',
              'items': <Object?>[],
            },
          });
        } else if (m['id'] == 'early-approval') {
          expect(m['result'], {'decision': 'accept'});
          peer.event('turn/completed', {
            'threadId': 'root',
            'turn': {'id': 'turn', 'status': 'completed', 'items': <Object?>[]},
          });
        }
      };
      session.acceptPrompt('run');
      final request = await offered.future;
      session.permissionReply(
        request.requestId,
        request.options
            .singleWhere((option) => option.kind == 'allow_once')
            .optionId,
      );
      await finished.future;
      expect(seen, ['before', 'permission', 'after']);
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'child-only dedup eviction emits a visible root omission notice',
    () async {
      await driver.newSession('/fixture');
      final events = <Json>[];
      driver.normalizeUpdate = (u) => [
        if (u.optionalNotice != null)
          ...TranscriptRecord.project(AgentEvent.notice(u.optionalNotice!)),
        ...TranscriptRecord.project(u.event ?? AgentEvent.notice(u.text)),
      ];
      driver.consumeNotification = (value) {
        if (value is Iterable<TranscriptRecord>) {
          for (final line in value) {
            events.add(jsonDecode(utf8.decode(line.encode())) as Json);
          }
        }
      };
      peer.event('thread/started', {
        'thread': {'id': 'child', 'parentThreadId': 'root'},
      });
      for (var i = 0; i < 4097; i++) {
        peer.event('item/completed', {
          'threadId': 'child',
          'turnId': 'ct',
          'item': {
            'id': 'i-$i',
            'type': 'agentMessage',
            'text': 'bounded child item',
          },
        });
      }
      // A correlated response is a stream-order barrier after all child items.
      final barrier = peer.client.request<void>(
        'barrier',
        {},
        decodeResult: (_) {},
      );
      peer.result(peer.writes.last['id']!, {});
      await barrier;
      expect(
        events.any(
          (e) => e['kind'] == 'notice' && '${e['text']}'.contains('4096'),
        ),
        true,
      );
    },
  );
  for (final closeWhileBlocked in [false, true]) {
    test(
      'unknown attribution retains shared reservation until delivery or close $closeWhileBlocked',
      () async {
        await driver.newSession('/fixture');
        var reserved = 0;
        driver.reserveEarly = (bytes) {
          reserved += bytes;
          return reserved <= 256 * 1024;
        };
        driver.releaseEarly = (bytes) => reserved -= bytes;
        driver.normalizeUpdate = (u) =>
            TranscriptRecord.project(u.event ?? AgentEvent.notice(u.text));
        final blocked = Completer<void>();
        RuntimeDelivery? owned;
        driver.consumeNotification = (value) async {
          if (value is RuntimeDelivery) {
            owned = value;
            await blocked.future;
            value.release();
            value.after?.call();
          }
        };
        peer.event('item/agentMessage/delta', {
          'threadId': 'child',
          'turnId': 'ct',
          'itemId': 'i',
          'delta': 'held child output',
        });
        await pumpCodex();
        expect(reserved, greaterThan(0));
        peer.event('thread/started', {
          'thread': {'id': 'child', 'parentThreadId': 'root'},
        });
        await pumpCodex();
        expect(owned, isNotNull);
        expect(
          reserved,
          greaterThan(0),
          reason: 'reader-to-relay transfer still owns the pending bytes',
        );
        if (closeWhileBlocked) await driver.close();
        blocked.complete();
        await pumpCodex();
        expect(reserved, 0);
      },
    );
  }
  test(
    'opaque native separators cannot merge child tools or dedup identities',
    () async {
      await driver.newSession('/fixture');
      final events = <Json>[];
      driver.normalizeUpdate = (u) =>
          TranscriptRecord.project(u.event ?? AgentEvent.notice(u.text));
      driver.consumeNotification = (value) {
        if (value is Iterable<TranscriptRecord>) {
          for (final line in value) {
            events.add(jsonDecode(utf8.decode(line.encode())) as Json);
          }
        }
      };
      for (final pair in [('a:', 'x'), ('a', ':x')]) {
        peer.event('thread/started', {
          'thread': {'id': pair.$1, 'parentThreadId': 'root'},
        });
        peer.event('item/completed', {
          'threadId': pair.$1,
          'turnId': 't',
          'item': {
            'id': pair.$2,
            'type': 'commandExecution',
            'command': 'echo fixture',
            'cwd': '/fixture',
            'status': 'completed',
            'commandActions': <Object?>[],
          },
        });
      }
      for (final pair in [('t:', 'x'), ('t', ':x')]) {
        peer.event('item/completed', {
          'threadId': 'a',
          'turnId': pair.$1,
          'item': {
            'id': pair.$2,
            'type': 'agentMessage',
            'text': 'distinct message',
          },
        });
      }
      await pumpCodex();
      await pumpCodex();
      expect(
        events
            .where((e) => e['kind'] == 'toolUpdate')
            .map((e) => e['toolCallId'])
            .toSet(),
        hasLength(2),
      );
      expect(events.where((e) => e['kind'] == 'agentText'), hasLength(2));
    },
  );
  test(
    'healthy optional config read timeout keeps native chat usable',
    () async {
      await driver.close();
      await peer.dispose();
      peer = CodexPeer(configReadTimeout: const Duration(milliseconds: 1));
      driver = CodexRuntimeDriver(peer.client, '0.166.0');
      peer.onWrite = (request) {
        if (request['method'] == 'thread/start') {
          expect((request['params'] as Json)['config'], isNull);
          peer.result(request['id']!, {
            'thread': {'id': 'root'},
            'model': 'fixture',
            'modelProvider': 'fixture',
            'cwd': '/fixture',
            'approvalPolicy': 'untrusted',
            'approvalsReviewer': 'user',
            'sandbox': <String, Object?>{},
          });
        }
      };
      final reason = await driver.prepareTools(
        '/fixture',
        mcpServers: [
          {
            'name': 'kumiko',
            'command': '/bridge',
            'args': <Object?>[],
            'env': [
              {'name': 'KUMIKO_TOOL_ENDPOINT', 'value': 'endpoint'},
              {'name': 'KUMIKO_TOOL_SECRET', 'value': 'private'},
              {'name': 'KUMIKO_UNIT', 'value': 'unit'},
            ],
          },
        ],
      );
      expect(reason, contains('timed out'));
      expect(peer.client.isClosed, false);
      expect(await driver.newSession('/fixture'), 'root');
    },
  );
  test(
    'optional config preparation does not hide a closed native transport',
    () async {
      peer.onWrite = (request) {
        if (request['method'] == 'config/read') unawaited(driver.close());
      };
      await expectLater(
        driver.prepareTools(
          '/fixture',
          mcpServers: [
            {'name': 'kumiko'},
          ],
        ),
        throwsA(isA<CodexProtocolException>()),
      );
      expect(peer.client.isClosed, true);
    },
  );
  test(
    'history page bytes reserve shared relay capacity before delivery',
    () async {
      var reads = 0;
      var reserved = 0;
      final observed = <int>[];
      driver.reserveEarly = (bytes) {
        reserved += bytes;
        return true;
      };
      driver.releaseEarly = (bytes) => reserved -= bytes;
      driver.consumeNotification = (value) async {
        observed.add(reserved);
        if (value is RuntimeDelivery) value.release();
      };
      peer.onWrite = (request) {
        if (request['method'] == 'thread/read') {
          peer.result(request['id']!, {
            'thread': {
              'id': 'root',
              'historyMode': 'legacy',
              'status': {'type': reads++ == 0 ? 'notLoaded' : 'idle'},
            },
          });
        } else if (request['method'] == 'thread/resume') {
          peer.result(request['id']!, {
            'thread': {
              'id': 'root',
              'historyMode': 'legacy',
              'status': {'type': 'idle'},
              'turns': [
                {
                  'id': 'old',
                  'status': 'completed',
                  'items': [
                    {
                      'id': 'message',
                      'type': 'agentMessage',
                      'text': 'history',
                    },
                  ],
                },
              ],
            },
          });
        }
      };
      await driver.loadSession('root', '/fixture');
      expect(observed, isNotEmpty);
      expect(observed.first, greaterThan(0));
      expect(reserved, 0);
    },
  );
  test('unknown profile MCP overlays cannot bypass absence proof', () async {
    peer.onWrite = (request) {
      if (request['method'] == 'config/read') {
        peer.result(request['id']!, {
          'config': <String, Object?>{},
          'layers': [
            {
              'config': {
                'profiles': {
                  'selected': {
                    'mcp_servers': {
                      'kumiko': {'command': 'user-owned'},
                    },
                  },
                },
              },
            },
          ],
        });
      }
    };
    final reason = await driver.prepareTools(
      '/fixture',
      mcpServers: [
        {
          'name': 'kumiko',
          'command': '/bridge',
          'args': <Object?>[],
          'env': [
            {'name': 'KUMIKO_TOOL_ENDPOINT', 'value': 'endpoint'},
            {'name': 'KUMIKO_TOOL_SECRET', 'value': 'private'},
            {'name': 'KUMIKO_UNIT', 'value': 'unit'},
          ],
        },
      ],
    );
    expect(reason, contains('profile'));
  });
  for (final loss in ['eof', 'failure', 'close']) {
    test('accepted native turn settles exactly once on $loss', () async {
      await driver.newSession('/fixture');
      var settlements = 0;
      final result = driver.prompt('root', 'fixture');
      final settled = result.then<Object?>(
        (_) {
          settlements++;
          return null;
        },
        onError: (Object error) {
          settlements++;
          return error;
        },
      );
      await pumpCodex();
      expect(driver.turnId, 'turn');
      if (loss == 'eof') {
        await peer.input.close();
      } else if (loss == 'failure') {
        peer.send({'id': true, 'result': {}});
      } else {
        await driver.close();
      }
      expect(await settled.timeout(const Duration(seconds: 1)), isNotNull);
      expect(driver.turnId, isNull);
      await driver.close();
      expect(settlements, 1);
    });
  }
  test(
    'early correlation shares relay capacity and releases on failure',
    () async {
      await driver.newSession('/fixture');
      var reserved = 0;
      driver.reserveEarly = (bytes) {
        if (reserved + bytes > 4096) return false;
        reserved += bytes;
        return true;
      };
      driver.releaseEarly = (bytes) => reserved -= bytes;
      peer.onWrite = (m) {};
      final turn = driver.prompt('root', 'fixture');
      final observed = turn.then<Object?>(
        (_) => null,
        onError: (Object e) => e,
      );
      peer.event('item/agentMessage/delta', {
        'threadId': 'root',
        'turnId': 'future',
        'itemId': 'item',
        'delta': 'held',
      });
      await pumpCodex();
      expect(reserved, greaterThan(0));
      peer.event('item/agentMessage/delta', {
        'threadId': 'root',
        'turnId': 'future',
        'itemId': 'item',
        'delta': List.filled(5000, 'x').join(),
      });
      expect(await observed.timeout(const Duration(seconds: 1)), isNotNull);
      expect(reserved, 0);
    },
  );
  test(
    'native Stop saturation admits no partial replies or state mutation',
    () async {
      await driver.newSession('/fixture');
      final session = AgentSession(
        sessionId: 'session',
        driver: driver,
        runId: 'run',
        nativeSessionId: 'root',
        onState: (_) {},
        onPermissionRequested: (_) {},
        onPermissionResolved: (_) {},
        onStopResult: (_) {},
        onTurnEnded: (_) {},
        enqueueEvents: (_) {},
      );
      session.ready(nativeSessionId: 'root');
      session.acceptPrompt('fixture');
      await pumpCodex();
      for (var i = 0; i < 2; i++) {
        peer.send({
          'id': 'permission-$i',
          'method': 'item/commandExecution/requestApproval',
          'params': {
            'threadId': 'root',
            'turnId': 'turn',
            'itemId': 'item-$i',
            'startedAtMs': 1,
            'availableDecisions': ['accept', 'decline'],
          },
        });
      }
      await pumpCodex();
      expect(session.pendingPermissionCount, 2);
      peer.blockedWrite = Completer<void>();
      final overhead = utf8
          .encode(
            '${jsonEncode({
              'id': 'fill',
              'result': {'padding': ''},
            })}\n',
          )
          .length;
      final fill = peer.client.replyAdmitted('fill', {
        'padding': List.filled(1024 * 1024 - overhead - 100, 'x').join(),
      });
      final before = peer.writes.length;
      expect(
        session.stop,
        throwsA(
          isA<RpcException>().having((e) => e.reason, 'reason', ErrorCode.busy),
        ),
      );
      expect(peer.writes.length, before);
      expect(session.pendingPermissionCount, 2);
      expect(session.state, AgentState.waitingApproval);
      peer.blockedWrite!.complete();
      await fill;
      session.dispose();
    },
  );
  test(
    'Stop is refused while the root turn identity is pending beside a child',
    () async {
      await driver.newSession('/fixture');
      peer.event('thread/started', {
        'thread': {
          'id': 'child',
          'parentThreadId': 'root',
          'status': {'type': 'active'},
        },
      });
      peer.event('turn/started', {
        'threadId': 'child',
        'turn': {
          'id': 'child-turn',
          'status': 'inProgress',
          'items': <Object?>[],
          'error': null,
        },
      });
      for (var i = 0; i < 5; i++) {
        await pumpCodex();
      }
      expect(driver.activeNativeTurns, {'child': 'child-turn'});
      final writes = <Json>[];
      // The root turn/start is never answered: its identity stays pending.
      peer.onWrite = writes.add;
      unawaited(driver.prompt('root', 'hello').then((_) {}, onError: (_) {}));
      await pumpCodex();
      expect(writes.where((m) => m['method'] == 'turn/start'), hasLength(1));
      expect(
        () => driver.cancelWithPermissions('root', const []),
        throwsA(
          isA<RpcException>().having((e) => e.reason, 'reason', ErrorCode.busy),
        ),
      );
      expect(writes.where((m) => m['method'] == 'turn/interrupt'), isEmpty);
    },
  );
  test(
    'a natively rejected turn/start keeps delegated activity complete',
    () async {
      await driver.newSession('/fixture');
      peer.event('thread/started', {
        'thread': {
          'id': 'child',
          'parentThreadId': 'root',
          'status': {'type': 'idle'},
        },
      });
      for (var i = 0; i < 5; i++) {
        await pumpCodex();
      }
      expect(driver.delegated.incomplete, isFalse);
      peer.onWrite = (m) {
        if (m['method'] == 'turn/start') {
          peer.send({
            'id': m['id'],
            'error': {'code': -32600, 'message': 'turn refused'},
          });
        }
      };
      await expectLater(
        driver.prompt('root', 'hello'),
        throwsA(isA<CodexRemoteException>()),
      );
      for (var i = 0; i < 5; i++) {
        await pumpCodex();
      }
      expect(driver.delegated.incomplete, isFalse);
    },
  );
  for (final threadId in <Object?>[null, 7, '']) {
    test('a native approval with threadId $threadId fails the run', () async {
      await driver.newSession('/fixture');
      final failures = <Object>[];
      driver.onFailure = failures.add;
      final writes = <Json>[];
      peer.onWrite = writes.add;
      peer.send({
        'id': 'bad-approval',
        'method': 'item/commandExecution/requestApproval',
        'params': {
          'threadId': ?threadId,
          'turnId': 'turn',
          'itemId': 'cmd',
          'startedAtMs': 1,
          'command': 'echo bad',
          'availableDecisions': ['accept', 'cancel'],
        },
      });
      for (var i = 0; i < 5; i++) {
        await pumpCodex();
      }
      expect(failures.single, isA<CodexProtocolException>());
      expect(driver.delegated.incomplete, isFalse);
      expect(writes.where((m) => m['id'] == 'bad-approval'), isEmpty);
    });
  }
  test('a prompt waits until the stopped turn has reported its end', () async {
    await driver.newSession('/fixture');
    var gate = Completer<void>();
    final ended = <AgentTurnEndedParams>[];
    final stops = <AgentStopResultParams>[];
    final session = AgentSession(
      sessionId: 'session',
      driver: driver,
      runId: 'run',
      nativeSessionId: 'root',
      onState: (_) {},
      onPermissionRequested: (_) {},
      onPermissionResolved: (_) {},
      onStopResult: stops.add,
      onTurnEnded: ended.add,
      // The transcript is blocked: the turn's end cannot be enqueued yet.
      enqueueEvents: (_) => gate.future,
    );
    addTearDown(session.dispose);
    session.ready(nativeSessionId: 'root');
    session.acceptPrompt('first');
    await pumpCodex();
    session.stop();
    peer.event('turn/completed', {
      'threadId': 'root',
      'turn': {
        'id': 'turn',
        'status': 'interrupted',
        'items': <Object?>[],
        'error': null,
      },
    });
    for (var i = 0; i < 10; i++) {
      await pumpCodex();
    }
    expect(stops.single.outcome, AgentStopOutcome.stopped);
    expect(session.state, AgentState.idle);
    expect(ended, isEmpty);
    expect(
      () => session.checkCanPrompt('second'),
      throwsA(
        isA<RpcException>().having(
          (e) => e.reason,
          'reason',
          ErrorCode.turnRunning,
        ),
      ),
    );
    gate.complete();
    gate = Completer<void>()..complete();
    for (var i = 0; i < 10; i++) {
      await pumpCodex();
    }
    expect(ended, hasLength(1));
    session.checkCanPrompt('second');
  });
  test(
    'explicit close remains available when native interrupt cannot fit',
    () async {
      await driver.newSession('/fixture');
      final session = AgentSession(
        sessionId: 'session',
        driver: driver,
        runId: 'run',
        nativeSessionId: 'root',
        onState: (_) {},
        onPermissionRequested: (_) {},
        onPermissionResolved: (_) {},
        onStopResult: (_) {},
        onTurnEnded: (_) {},
        enqueueEvents: (_) {},
      );
      addTearDown(session.dispose);
      session.ready(nativeSessionId: 'root');
      session.acceptPrompt('fixture');
      await pumpCodex();
      peer.blockedWrite = Completer<void>();
      final overhead = utf8
          .encode(
            '${jsonEncode({
              'id': 'fill',
              'result': {'padding': ''},
            })}\n',
          )
          .length;
      peer.client.replyAdmitted('fill', {
        'padding': List.filled(1024 * 1024 - overhead - 10, 'x').join(),
      }).ignore();
      expect(session.beginClosing, returnsNormally);
      expect(session.state, AgentState.closing);
    },
  );
  test('bounded item identity eviction is visibly marked once', () async {
    await driver.newSession('/fixture');
    driver.prompt('root', 'fixture').ignore();
    await pumpCodex();
    final marked = Completer<void>();
    var notices = 0;
    driver.normalizeUpdate = (update) {
      if (update.optionalNotice?.contains('identity') ?? false) {
        notices++;
        if (!marked.isCompleted) marked.complete();
      }
      return const <TranscriptRecord>[];
    };
    for (var i = 0; i < 4098; i++) {
      peer.event('item/completed', {
        'threadId': 'root',
        'turnId': 'turn',
        'item': {'id': 'item-$i', 'type': 'agentMessage', 'text': ''},
      });
    }
    await marked.future.timeout(const Duration(seconds: 5));
    await pumpCodex();
    expect(notices, 1);
  });

  group('normalized fields under agent-transcript-v1', () {
    late List<AgentEvent> seen;
    // Every line as the desktop receives it.
    late List<String> raw;
    void collect(Iterable<TranscriptRecord> records) {
      for (final line in records) {
        final text = utf8.decode(line.encode());
        raw.add(text);
        seen.add(AgentEvent.fromJson(jsonDecode(text) as Json));
      }
    }

    setUp(() {
      seen = [];
      raw = [];
      driver.transcriptFields = true;
      driver.normalizeUpdate = (u) => TranscriptRecord.project(
        u.event ??
            (u.kind == AgentEventKind.notice
                ? AgentEvent.notice(u.text)
                : AgentEvent.text(u.kind, u.text)),
      );
      driver.consumeNotification = (value) {
        if (value is RuntimeDelivery) {
          collect(value.admitRecords());
          value.release();
          value.after?.call();
        } else if (value is Iterable<TranscriptRecord>) {
          collect(value);
        }
      };
    });

    Future<void> live(List<(String, Json)> items) async {
      await driver.newSession('/fixture');
      driver.prompt('root', 'fixture').ignore();
      await pumpCodex();
      for (final (method, item) in items) {
        peer.event(method, {
          'threadId': 'root',
          'turnId': 'turn',
          'item': item,
        });
      }
      await pumpCodex();
      await pumpCodex();
    }

    Future<void> history(List<Json> items) async {
      var reads = 0;
      peer.onWrite = (m) {
        if (m['method'] == 'thread/read') {
          peer.result(m['id']!, {
            'thread': {
              'id': 'root',
              'historyMode': 'legacy',
              'status': {'type': reads++ == 0 ? 'notLoaded' : 'idle'},
            },
          });
        } else if (m['method'] == 'thread/resume') {
          peer.result(m['id']!, {
            'thread': {
              'id': 'root',
              'historyMode': 'legacy',
              'status': {'type': 'idle'},
              'turns': [
                {'id': 'old', 'status': 'completed', 'items': items},
              ],
            },
          });
        }
      };
      await driver.loadSession('root', '/fixture');
    }

    Json command(String status, {int? exitCode, String id = 'c1'}) => {
      'id': id,
      'type': 'commandExecution',
      'command': 'dart test',
      'cwd': '/fixture',
      'status': status,
      'commandActions': <Object?>[],
      'exitCode': ?exitCode,
    };

    Json dynamicCall(String status, {List<Json>? items, bool? success}) => {
      'id': 'd1',
      'type': 'dynamicToolCall',
      'tool': 'lookup',
      'arguments': {'query': 'kumiko'},
      'status': status,
      'contentItems': items,
      'success': success,
    };

    Iterable<AgentEvent> tools() => seen.where(
      (e) =>
          e.kind == AgentEventKind.tool || e.kind == AgentEventKind.toolUpdate,
    );

    String? outputText(AgentEvent event) => [
      for (final item in event.content)
        if (item case {'content': {'text': final String text}}) text,
    ].join('\n');

    test('command start shows a running run line before completion', () async {
      await live([('item/started', command('inProgress'))]);
      final event = tools().single;
      expect(event.kind, AgentEventKind.tool);
      expect(event.category, AgentToolCategory.run);
      expect(event.subject, 'dart test');
      expect(event.state, AgentToolState.running);
    });

    test(
      'completed command with exit code 1 maps to failed with its exit code',
      () async {
        await live([
          ('item/started', command('inProgress')),
          ('item/completed', command('completed', exitCode: 1)),
        ]);
        final done = tools().last;
        expect(done.category, AgentToolCategory.run);
        expect(done.subject, 'dart test');
        expect(done.state, AgentToolState.failed);
        expect(done.exitCode, 1);
        expect(done.status, 'completed');
      },
    );

    test('unknown status after running sends no state', () async {
      await live([
        ('item/started', command('inProgress')),
        ('item/completed', command('paused')),
      ]);
      expect(tools().first.state, AgentToolState.running);
      expect(tools().last.state, isNull);
      expect(tools().last.status, 'paused');
    });

    test(
      'file change adding and updating maps to edit with both diffs',
      () async {
        await live([
          (
            'item/completed',
            {
              'id': 'f1',
              'type': 'fileChange',
              'status': 'completed',
              'changes': [
                {
                  'path': 'lib/new.dart',
                  'kind': {'type': 'add'},
                  'diff': 'one\ntwo\n',
                },
                {
                  'path': 'lib/old.dart',
                  'kind': {'type': 'update', 'move_path': null},
                  'diff': '@@ -1 +1 @@\n-a\n+b\n',
                },
              ],
            },
          ),
        ]);
        final event = tools().single;
        expect(event.category, AgentToolCategory.edit);
        expect(event.subject, 'lib/new.dart');
        expect(event.content.map((c) => c['path']), [
          'lib/new.dart',
          'lib/old.dart',
        ]);
        expect(event.linesAdded, 3);
        expect(event.linesRemoved, 1);
        expect(event.diffFormat, AgentDiffFormat.texts);
      },
    );

    test('file change cuts a long-escaping diff and keeps it first', () async {
      // 50000 control characters escape to about 300 KiB of JSON: over the
      // selection budget unless the item bound is applied first.
      await live([
        (
          'item/completed',
          {
            'id': 'f4',
            'type': 'fileChange',
            'status': 'completed',
            'changes': [
              {
                'path': 'lib/control.txt',
                'kind': {'type': 'add'},
                'diff': '\u0001' * 50000,
              },
              {
                'path': 'lib/small.txt',
                'kind': {'type': 'add'},
                'diff': 'small\n',
              },
            ],
          },
        ),
      ]);
      final event = tools().single;
      expect(event.subject, 'lib/control.txt');
      expect(event.content.map((c) => c['path']), [
        'lib/control.txt',
        'lib/small.txt',
      ]);
      expect(event.truncated, isTrue);
    });

    test('file change content is an ordered prefix of its changes', () async {
      Json change(String path, String diff) => {
        'path': path,
        'kind': {'type': 'add'},
        'diff': diff,
      };
      // Each large diff fits on its own; the fourth passes the budget, and
      // the small fifth is not shown in its place.
      await live([
        (
          'item/completed',
          {
            'id': 'f5',
            'type': 'fileChange',
            'status': 'completed',
            'changes': [
              for (var i = 0; i < 4; i++) change('lib/big$i.txt', 'a' * 62000),
              change('lib/small.txt', 'small\n'),
            ],
          },
        ),
      ]);
      final event = tools().single;
      expect(event.content.map((c) => c['path']), [
        'lib/big0.txt',
        'lib/big1.txt',
        'lib/big2.txt',
      ]);
      expect(event.omittedItems, 2);
    });

    test('an older desktop keeps its file change selection', () async {
      driver.transcriptFields = false;
      Json change(String path, String diff) => {
        'path': path,
        'kind': {'type': 'add'},
        'diff': diff,
      };
      await live([
        (
          'item/completed',
          {
            'id': 'f6',
            'type': 'fileChange',
            'status': 'completed',
            'changes': [
              for (var i = 0; i < 4; i++) change('lib/big$i.txt', 'a' * 62000),
              change('lib/small.txt', 'small\n'),
            ],
          },
        ),
      ]);
      // A change past the budget is skipped and a later one still fits.
      final event = tools().single;
      expect(event.content.map((c) => c['path']), [
        'lib/big0.txt',
        'lib/big1.txt',
        'lib/big2.txt',
        'lib/small.txt',
      ]);
      expect(event.omittedItems, 1);
    });

    test('file change only deleting is texts without counts', () async {
      await live([
        (
          'item/completed',
          {
            'id': 'f3',
            'type': 'fileChange',
            'status': 'completed',
            'changes': [
              {
                'path': 'lib/gone.dart',
                'kind': {'type': 'delete'},
                'diff': '@@ -1 +1 @@\n-x\n+y\n',
              },
            ],
          },
        ),
      ]);
      final event = tools().single;
      expect(event.linesAdded, isNull);
      expect(event.linesRemoved, isNull);
      expect(event.diffFormat, AgentDiffFormat.texts);
    });

    test('file change updating and deleting is texts', () async {
      // The deleted file's own text looks like a patch; it is not one.
      await live([
        (
          'item/completed',
          {
            'id': 'f2',
            'type': 'fileChange',
            'status': 'completed',
            'changes': [
              {
                'path': 'lib/old.dart',
                'kind': {'type': 'update', 'move_path': null},
                'diff': '@@ -1 +1 @@\n-a\n+b\n',
              },
              {
                'path': 'lib/gone.dart',
                'kind': {'type': 'delete'},
                'diff': '@@ -1 +1 @@\n-x\n+y\n',
              },
            ],
          },
        ),
      ]);
      final event = tools().single;
      expect(event.linesAdded, 1);
      expect(event.linesRemoved, 1);
      expect(event.diffFormat, AgentDiffFormat.texts);
    });

    test('negotiated dynamic tool call updates one card from running to succeeded with text', () async {
      await live([
        ('item/started', dynamicCall('inProgress')),
        (
          'item/completed',
          dynamicCall(
            'completed',
            success: true,
            items: [
              {'type': 'inputText', 'text': 'found it'},
            ],
          ),
        ),
      ]);
      final events = tools().toList();
      expect(events.map((e) => e.toolCallId).toSet(), hasLength(1));
      expect(events.first.kind, AgentEventKind.tool);
      expect(events.first.verb, 'lookup');
      expect(events.first.category, AgentToolCategory.other);
      expect(events.first.state, AgentToolState.running);
      expect(
        [for (final e in events.first.input!) (e.name, e.value)],
        [('query', 'kumiko')],
      );
      // Only a command execution names its subject entry.
      expect(events.first.subjectInput, isNull);
      expect(events.last.state, AgentToolState.succeeded);
      expect(outputText(events.last), 'found it');
    });

    for (final negotiated in [false, true]) {
      test('MCP text items join as the ${negotiated ? 'negotiated' : 'older'} '
          'desktop expects', () async {
        driver.transcriptFields = negotiated;
        await live([
          (
            'item/completed',
            {
              'id': 'm2',
              'type': 'mcpToolCall',
              'server': 'docs',
              'tool': 'search',
              'arguments': <String, Object?>{},
              'status': 'completed',
              'result': {
                'content': [
                  {'type': 'text', 'text': 'first\n'},
                  {'type': 'text', 'text': ''},
                  {'type': 'text', 'text': 'second'},
                ],
              },
              'error': null,
            },
          ),
        ]);
        expect(
          outputText(tools().single),
          negotiated ? 'first\nsecond' : 'first\n\n\nsecond',
        );
      });
    }

    test('negotiated MCP call maps category, verb, input and state', () async {
      Json mcpCall(String status, {Json? result}) => {
        'id': 'm1',
        'type': 'mcpToolCall',
        'server': 'docs',
        'tool': 'search',
        'arguments': {'query': 'kumiko', 'limit': 3},
        'status': status,
        'result': result,
        'error': null,
      };
      await live([
        ('item/started', mcpCall('inProgress')),
        (
          'item/completed',
          mcpCall(
            'completed',
            result: {
              'content': [
                {'type': 'text', 'text': 'two hits'},
              ],
            },
          ),
        ),
      ]);
      final events = tools().toList();
      expect(events.map((e) => e.toolCallId).toSet(), hasLength(1));
      for (final event in events) {
        expect(event.category, AgentToolCategory.mcp);
        expect(event.verb, 'docs.search');
        expect(
          [for (final e in event.input!) (e.name, e.value)],
          [('query', 'kumiko'), ('limit', '3')],
        );
      }
      expect(events.first.state, AgentToolState.running);
      expect(events.last.state, AgentToolState.succeeded);
      expect(outputText(events.last), 'two hits');
    });

    test('dynamic text items keep their own line ends', () async {
      await live([
        (
          'item/completed',
          dynamicCall(
            'completed',
            success: true,
            items: [
              {'type': 'inputText', 'text': 'first\n'},
              {'type': 'inputText', 'text': 'second\n'},
            ],
          ),
        ),
      ]);
      expect(outputText(tools().single), 'first\nsecond\n');
    });

    test(
      'dynamic tool input is redacted by the mapping before its bounds',
      () async {
        final secret = 'KUMIKO-CODEX-SECRET-${'0123456789' * 30}';
        driver.mappingRedact = (text) => text.replaceAll(secret, '<redacted>');
        await live([
          (
            'item/started',
            {
              ...dynamicCall('inProgress'),
              'arguments': {'q$secret': 'find $secret'},
            },
          ),
        ]);
        expect(
          [for (final e in tools().single.input!) (e.name, e.value)],
          [('q<redacted>', 'find <redacted>')],
        );
      },
    );

    test('dynamic tool output is redacted before its bound, so text that fits '
        'after redaction is kept whole', () async {
      final secret = 'KUMIKO-CODEX-SECRET-${'0123456789' * 100}';
      driver.mappingRedact = (text) => text.replaceAll(secret, '<redacted>');
      // Over the item bound raw, well under it once redacted.
      final raw = '${List.filled(80, secret).join(' ')} the end';
      expect(utf8.encode(raw).length, greaterThan(maxAgentToolItemBytes));
      await live([
        (
          'item/completed',
          dynamicCall(
            'completed',
            success: true,
            items: [
              {'type': 'inputText', 'text': raw},
            ],
          ),
        ),
      ]);
      final event = tools().single;
      expect(outputText(event), endsWith(' the end'));
      expect(outputText(event), isNot(contains(secret)));
      expect(event.truncated, isNot(isTrue));
    });

    test('failed dynamic tool call shows its error text', () async {
      await live([
        (
          'item/completed',
          dynamicCall(
            'failed',
            success: false,
            items: [
              {'type': 'inputText', 'text': 'lookup failed: no index'},
            ],
          ),
        ),
      ]);
      final event = tools().single;
      expect(event.state, AgentToolState.failed);
      expect(outputText(event), 'lookup failed: no index');
    });

    test('historical dynamic tool call with an image item is succeeded with an image note', () async {
      await history([
        dynamicCall(
          'completed',
          success: true,
          items: [
            {'type': 'inputImage', 'imageUrl': 'https://example.invalid/i.png'},
          ],
        ),
      ]);
      final event = tools().single;
      expect(event.state, AgentToolState.succeeded);
      expect(jsonEncode(event.toJson()), isNot(contains('example.invalid')));
      expect(event.content, [
        {'type': 'note', 'text': codexImageOutputNote},
      ]);
      expect(outputText(event), isEmpty);
    });

    test('an image note survives text output cut at its bound', () async {
      await history([
        dynamicCall(
          'completed',
          success: true,
          items: [
            {'type': 'inputText', 'text': 'x' * (maxAgentToolItemBytes + 10)},
            {'type': 'inputImage', 'imageUrl': 'https://example.invalid/i.png'},
          ],
        ),
      ]);
      final event = tools().single;
      expect(event.toJson()['contentTruncated'], isTrue);
      expect(event.content.last, {
        'type': 'note',
        'text': codexImageOutputNote,
      });
      expect(outputText(event), isNot(contains(codexImageOutputNote)));
    });

    test(
      'a command carries its whole command and working folder as input',
      () async {
        final long = 'dart test ${'test/agent/codex_driver_test.dart ' * 12}';
        await live([
          (
            'item/started',
            {...command('inProgress'), 'command': long, 'cwd': '/repo'},
          ),
        ]);
        final event = tools().single;
        expect(event.subject, long);
        expect(
          [for (final e in event.input!) (e.name, e.value)],
          [('command', long), ('cwd', '/repo')],
        );
        expect(event.inputClipped, isNot(isTrue));
      },
    );

    test(
      'a command input is redacted by the mapping before its bounds',
      () async {
        final secret = 'KUMIKO-CODEX-SECRET-${'0123456789' * 30}';
        driver.mappingRedact = (text) => text.replaceAll(secret, '<redacted>');
        await live([
          (
            'item/started',
            {
              ...command('inProgress'),
              'command': 'deploy --token $secret ${'x' * 800}',
              'cwd': '/repo/$secret',
            },
          ),
        ]);
        expect(
          [for (final e in tools().single.input!) (e.name, e.value)],
          [
            ('command', 'deploy --token <redacted> ${'x' * 800}'),
            ('cwd', '/repo/<redacted>'),
          ],
        );
        expect(tools().single.inputClipped, isNot(isTrue));
      },
    );

    test('history command first seen completed maps to succeeded', () async {
      await history([command('completed', exitCode: 0)]);
      final event = tools().single;
      expect(event.state, AgentToolState.succeeded);
      expect(event.exitCode, 0);
    });

    test('history command first seen declined maps to declined', () async {
      await history([command('declined')]);
      expect(tools().single.state, AgentToolState.declined);
    });

    test('webSearch sleep and unknown items add no tool line', () async {
      await live([
        ('item/started', {'id': 'w', 'type': 'webSearch', 'query': 'q'}),
        ('item/started', {'id': 's', 'type': 'sleep', 'durationMs': 5}),
        (
          'item/started',
          {'id': 'u', 'type': 'somethingNew', 'status': 'inProgress'},
        ),
      ]);
      expect(tools(), isEmpty);
    });

    test(
      'command without status is still rejected under the capability',
      () async {
        await driver.newSession('/fixture');
        driver.prompt('root', 'fixture').ignore();
        await pumpCodex();
        final failed = Completer<Object>();
        driver.onFailure = failed.complete;
        peer.event('item/started', {
          'threadId': 'root',
          'turnId': 'turn',
          'item': command('inProgress')..remove('status'),
        });
        expect(await failed.future, isA<CodexProtocolException>());
        expect(tools(), isEmpty);
      },
    );

    group('oversized identity', () {
      late AgentSession session;
      setUp(() async {
        await driver.newSession('/fixture');
        session = AgentSession(
          sessionId: 'session',
          driver: driver,
          runId: 'run',
          nativeSessionId: 'root',
          transcriptFields: true,
          onState: (_) {},
          onPermissionRequested: (_) {},
          onPermissionResolved: (_) {},
          onStopResult: (_) {},
          onTurnEnded: (_) {},
          enqueueEvents: collect,
        );
        addTearDown(session.dispose);
        session.ready(nativeSessionId: 'root');
      });

      // A delegated thread's identity and the item's compose the call's.
      final thread = 't' * (2 * 1024);
      Future<void> turn(List<String> ids) async {
        session.acceptPrompt('fixture');
        await pumpCodex();
        peer.event('thread/started', {
          'thread': {'id': thread, 'parentThreadId': 'root'},
        });
        for (final id in ids) {
          peer.event('item/started', {
            'threadId': thread,
            'turnId': 'child-turn',
            'item': command('inProgress', id: id),
          });
          // Streamed output takes its own path to a sparse tool update.
          for (var n = 0; n < 3; n++) {
            peer.event('item/commandExecution/outputDelta', {
              'threadId': thread,
              'turnId': 'child-turn',
              'itemId': id,
              'delta': 'line $n\n',
            });
          }
          peer.event('item/completed', {
            'threadId': thread,
            'turnId': 'child-turn',
            'item': command('completed', id: id, exitCode: 0),
          });
        }
        await pumpCodex();
        await pumpCodex();
      }

      Iterable<AgentEvent> notices() => seen.where(
        (e) => e.kind == AgentEventKind.notice && e.text == omittedToolNotice,
      );

      test('5 KiB composed identity omits the call with one notice', () async {
        await turn(['i' * (3 * 1024)]);
        expect(tools(), isEmpty);
        expect(notices(), hasLength(1));
      });

      test('updates of omitted calls in one turn send one notice', () async {
        await turn(['a' * (3 * 1024), 'b' * (3 * 1024), 'short']);
        // Only the valid call reaches the transcript: its start, its three
        // output updates and its completion.
        expect(tools().map((e) => e.toolCallId).toSet(), hasLength(1));
        expect(tools().first.toolCallId, endsWith('short'));
        expect(tools(), hasLength(5));
        expect(tools().first.state, AgentToolState.running);
        expect(tools().last.state, AgentToolState.succeeded);
        expect(notices(), hasLength(1));
      });
      test(
        'omitted calls take no place in the streamed-output cache',
        () async {
          session.acceptPrompt('fixture');
          await pumpCodex();
          peer.event('thread/started', {
            'thread': {'id': thread, 'parentThreadId': 'root'},
          });
          void delta(String id, String text) =>
              peer.event('item/commandExecution/outputDelta', {
                'threadId': thread,
                'turnId': 'child-turn',
                'itemId': id,
                'delta': text,
              });
          peer.event('item/started', {
            'threadId': thread,
            'turnId': 'child-turn',
            'item': command('inProgress', id: 'short'),
          });
          delta('short', 'first\n');
          // More oversized calls than the cache holds stream between the
          // valid call's two deltas.
          for (var i = 0; i < 40; i++) {
            delta('$i${'i' * (3 * 1024)}', 'big\n');
          }
          delta('short', 'second\n');
          await pumpCodex();
          await pumpCodex();
          final last = tools().last;
          expect(last.toolCallId, endsWith('short'));
          expect(last.content.single['content'], {
            'type': 'text',
            'text': 'first\nsecond\n',
          });
          expect(last.truncated, isFalse);
          expect(notices(), hasLength(1));
        },
      );
    });

    group('identity through session redaction', () {
      final secret = 'KUMIKO-CODEX-SECRET-${'0123456789' * 100}';
      final ids = DesktopIds(() => [secret]);
      late AgentSession session;
      setUp(() async {
        await driver.newSession('/fixture');
        session = AgentSession(
          sessionId: 'session',
          driver: driver,
          runId: 'run',
          nativeSessionId: 'root',
          transcriptFields: true,
          onState: (_) {},
          onPermissionRequested: (_) {},
          onPermissionResolved: (_) {},
          onStopResult: (_) {},
          onTurnEnded: (_) {},
          redact: (text) => text.replaceAll(secret, '<redacted>'),
          secrets: () => [secret],
          // As the host's desktop id mapping passes them on.
          enqueueEvents: (records) => collect(records.expand(ids.record)),
        );
        addTearDown(session.dispose);
        session.ready(nativeSessionId: 'root');
      });

      Future<void> turn(String thread, String id) async {
        session.acceptPrompt('fixture');
        await pumpCodex();
        peer.event('thread/started', {
          'thread': {'id': thread, 'parentThreadId': 'root'},
        });
        peer.event('item/started', {
          'threadId': thread,
          'turnId': 'child-turn',
          'item': command('inProgress', id: id),
        });
        await pumpCodex();
        await pumpCodex();
      }

      test(
        'a run secret in thread and item ids reaches no desktop message',
        () async {
          final thread = 'child-$secret';
          session.acceptPrompt('fixture');
          await pumpCodex();
          peer.event('thread/started', {
            'thread': {'id': thread, 'parentThreadId': 'root'},
          });
          for (final id in ['a-$secret', 'b-$secret']) {
            peer.event('item/started', {
              'threadId': thread,
              'turnId': 'child-turn',
              'item': command('inProgress', id: id),
            });
            peer.event('item/commandExecution/outputDelta', {
              'threadId': thread,
              'turnId': 'child-turn',
              'itemId': id,
              'delta': 'line\n',
            });
            peer.event('item/completed', {
              'threadId': thread,
              'turnId': 'child-turn',
              'item': command('completed', id: id, exitCode: 0),
            });
          }
          peer.event('item/agentMessage/delta', {
            'threadId': thread,
            'turnId': 'child-turn',
            'itemId': 'message',
            'delta': 'child text',
          });
          await pumpCodex();
          await pumpCodex();
          expect(raw, isNotEmpty);
          for (final line in raw) {
            expect(line, isNot(contains('KUMIKO-CODEX-SECRET')));
          }
          // Each call's start, output and completion share one stand-in.
          final ids = [for (final e in tools()) e.toolCallId];
          expect(ids, hasLength(6));
          expect(ids.toSet(), hasLength(2));
          expect(ids.sublist(0, 3).toSet(), hasLength(1));
          expect(ids.every((id) => id!.startsWith('redacted-')), isTrue);
          // The thread maps to one stand-in on tool and text events alike.
          final text = seen.where((e) => e.kind == AgentEventKind.agentText);
          expect(text, isNotEmpty);
          final threads = {
            for (final e in [...tools(), ...text]) e.threadId,
          };
          expect(threads, hasLength(1));
          expect(threads.single, startsWith('redacted-'));
        },
      );

      test('an id without a run secret is sent as it is', () async {
        await turn('child', 'c1');
        final event = tools().single;
        expect(event.threadId, 'child');
        expect(event.toolCallId, '5:child2:c1');
      });

      test(
        'an oversized identity is omitted even when redaction would shrink it',
        () async {
          // Each part is within its own bound; composed they are about 5 KiB
          // as sent, and about 2 KiB once the item id is redacted.
          await turn('t' * (2 * 1024), '$secret$secret$secret');
          expect(tools(), isEmpty);
          expect(
            seen.where(
              (e) =>
                  e.kind == AgentEventKind.notice &&
                  e.text == omittedToolNotice,
            ),
            hasLength(1),
          );
        },
      );
    });
  });
}
