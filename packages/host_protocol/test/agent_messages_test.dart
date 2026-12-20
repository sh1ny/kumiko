import 'dart:convert';

import 'package:host_protocol/host_protocol.dart';
import 'package:test/test.dart';

import 'support/sinks.dart';

const _profile = RuntimeProfile(
  id: 'p',
  name: 'Claude',
  runtimeKind: 'claude',
  executable: 'node',
  args: ['a b', '"quoted"', ''],
  env: {'X': '值'},
);

Matcher _invalid() => throwsA(
  isA<RpcException>().having(
    (e) => e.reason,
    'reason',
    ErrorCode.invalidParams,
  ),
);

void main() {
  group('Kumiko tools status (additive, no version bump)', () {
    Json rt(Json wire) => jsonDecode(jsonEncode(wire)) as Json;
    const adapter = AgentAdapter(name: 'claude', version: '1');

    test('state without or with a tools field round-trips', () {
      final bare = {'sessionId': 's', 'seq': 3, 'state': 'idle'};
      final parsedBare = AgentStateParams.fromJson(rt(bare));
      expect(parsedBare.tools, isNull);
      expect(parsedBare.toJson(), bare);

      const unavailable = AgentTools(
        AgentToolsStatus.unavailable,
        reason: 'endpoint-unavailable: path too long',
      );
      for (final tools in [
        const AgentTools(AgentToolsStatus.notYetUsed),
        const AgentTools(AgentToolsStatus.connected),
        const AgentTools(AgentToolsStatus.notStarted),
        unavailable,
      ]) {
        final wire = AgentStateParams(
          sessionId: 's',
          seq: 4,
          state: AgentState.running,
          tools: tools,
        ).toJson();
        expect(wire['tools'], {
          'status': tools.status.name,
          'reason': ?tools.reason,
        });
        final back = AgentStateParams.fromJson(rt(wire));
        expect(back.tools!.status, tools.status);
        expect(back.tools!.reason, tools.reason);
        expect(back.toJson(), wire);
      }
      expect(unavailable.toJson(), {
        'status': 'unavailable',
        'reason': 'endpoint-unavailable: path too long',
      });
    });

    test('an unknown tools status is tolerated as unknown', () {
      final parsed = AgentStateParams.fromJson(
        rt({
          'sessionId': 's',
          'seq': 5,
          'state': 'idle',
          'tools': {'status': 'quantum', 'extra': 1},
        }),
      );
      expect(parsed.seq, 5);
      expect(parsed.state, AgentState.idle);
      expect(parsed.tools!.status, AgentToolsStatus.unknown);
      expect(
        AgentStateParams.fromJson(parsed.toJson()).tools!.status,
        AgentToolsStatus.unknown,
      );
    });

    test('a malformed tools field never rejects the state message', () {
      for (final bad in <Object?>[
        'x',
        3,
        {'status': 7},
        <Object?>[],
      ]) {
        final parsed = AgentStateParams.fromJson(
          rt({'sessionId': 's', 'seq': 1, 'state': 'idle', 'tools': bad}),
        );
        expect(parsed.state, AgentState.idle);
        expect(
          parsed.tools?.status ?? AgentToolsStatus.unknown,
          AgentToolsStatus.unknown,
        );
      }
    });

    test('start and Continue results carry tools; older results decode', () {
      const tools = AgentTools(AgentToolsStatus.notYetUsed);
      final start = const AgentStartResult(
        sessionId: 's',
        eventChannel: 1,
        adapter: adapter,
        capabilities: [],
        tools: tools,
      ).toJson();
      expect(start['tools'], {'status': 'notYetUsed'});
      expect(
        AgentStartResult.fromJson(rt(start)).tools!.status,
        AgentToolsStatus.notYetUsed,
      );
      final cont = const AgentContinueResult(
        eventChannel: 2,
        adapter: adapter,
        capabilities: [],
        mode: AgentContinueMode.load,
        tools: AgentTools(AgentToolsStatus.unavailable, reason: 'r'),
      ).toJson();
      final contBack = AgentContinueResult.fromJson(rt(cont));
      expect(contBack.tools!.status, AgentToolsStatus.unavailable);
      expect(contBack.tools!.reason, 'r');

      final old = Map<String, Object?>.of(start)..remove('tools');
      expect(AgentStartResult.fromJson(rt(old)).tools, isNull);
      expect(AgentStartResult.fromJson(rt(old)).toJson(), old);
      final oldCont = Map<String, Object?>.of(cont)..remove('tools');
      expect(AgentContinueResult.fromJson(rt(oldCont)).tools, isNull);
    });
  });

  final requests = {
    Method.runtimeList: 'runtime/list',
    Method.runtimeSave: 'runtime/save',
    Method.runtimeRemove: 'runtime/remove',
    Method.runtimeSetDefault: 'runtime/setDefault',
    Method.agentStart: 'agent/start',
    Method.agentContinue: 'agent/continue',
    Method.agentAttach: 'agent/attach',
    Method.agentPrompt: 'agent/prompt',
    Method.agentStop: 'agent/stop',
    Method.agentPermissionReply: 'agent/permissionReply',
    Method.agentClose: 'agent/close',
    Method.agentRelease: 'agent/release',
    Method.agentRecords: 'agent/records',
    Method.agentDraftSave: 'agent/draftSave',
    Method.agentDraftLoad: 'agent/draftLoad',
    Method.agentDraftReset: 'agent/draftReset',
  };
  test('transcript fields capability has its fixed wire name', () {
    expect(Capability.agentTranscriptV1, 'agent-transcript-v1');
  });

  test('all request names are gated; notifications are not gated', () {
    expect(Capability.agent, 'agent');
    requests.forEach((method, wire) {
      expect(method, wire);
      expect(methodCapability[method], Capability.agent);
    });
    final notifications = {
      Method.agentState: 'agent/state',
      Method.agentPermissionRequested: 'agent/permissionRequested',
      Method.agentPermissionResolved: 'agent/permissionResolved',
      Method.agentStopResult: 'agent/stopResult',
      Method.agentTurnEnded: 'agent/turnEnded',
      Method.agentExited: 'agent/exited',
      Method.agentCloseFailed: 'agent/closeFailed',
      Method.agentDraftStoreReady: 'agent/draftStoreReady',
    };
    notifications.forEach((method, wire) {
      expect(method, wire);
      expect(methodCapability.containsKey(method), isFalse);
    });
  });

  group('profile settings wire format', () {
    const fingerprint =
        '0123456789abcdef'
        '0123456789abcdef0123456789abcdef0123456789abcdef';

    test(
      'a built-in profile carries its launch base and explicit settings',
      () {
        final wire = {
          'id': 'builtin:claude-code',
          'name': 'Claude Code',
          'runtimeKind': 'claude-code',
          'executable': 'node',
          'baseArgs': ['driver.js'],
          'args': ['--debug'],
          'env': <String, String>{},
          'program': 'claude.exe',
          'model': 'opus',
          'reasoningEffort': 'high',
          'permissions': 'acceptEdits',
        };
        expect(RuntimeProfile.fromJson(wire).toJson(), wire);
        for (final (field, bad) in [
          ('model', '@file'),
          ('reasoningEffort', 'extreme'),
          ('permissions', 'trusted'),
          ('baseArgs', [true]),
        ]) {
          expect(
            () => RuntimeProfile.fromJson({...wire, field: bad}),
            _invalid(),
          );
        }
      },
    );

    test('the settings mutations and one-shot override round-trip', () {
      final save = {'profile': _profile.toJson(), 'makeDefault': true};
      expect(RuntimeSaveParams.fromJson(save).toJson(), save);
      final start = {'workspaceId': 'w', 'startAnyway': true};
      expect(AgentStartParams.fromJson(start).toJson(), start);
      expect(RuntimeResetParams.fromJson({'id': 'builtin:omp'}).toJson(), {
        'id': 'builtin:omp',
      });
      expect(
        RuntimeSetLevelParams.fromJson({'level': 'approveForMe'}).toJson(),
        {'level': 'approveForMe'},
      );
      expect(
        () => RuntimeSetLevelParams.fromJson({'level': 'trusted'}),
        _invalid(),
      );
      expect(methodCapability[Method.runtimeReset], Capability.agent);
      expect(methodCapability[Method.runtimeSetLevel], Capability.agent);
    });

    test('protocol: One flag repeated with different values', () {
      final wire = {
        'generation': 7,
        'level': 'approveForMe',
        'profiles': [
          {
            'id': 'p',
            'name': 'OMP',
            'runtimeKind': 'omp',
            'executable': 'omp',
            'args': [
              '--mode',
              'rpc',
              '--approval-mode=never',
              '--approval-mode=always-ask',
            ],
            'env': <String, String>{},
          },
          {..._profile.toJson(), 'id': 'codex-p', 'runtimeKind': 'codex'},
        ],
        'defaults': <Json>[],
        'statuses': {
          'p': {
            'settings': {
              'applied': true,
              'level': 'acceptEdits',
              'inPlaceOf': 'approveForMe',
              'nativeMode': 'write',
              'appliedBy': 'commandLine',
            },
            'edited': false,
            'fingerprint': fingerprint,
            'managedArguments': [
              {
                'flag': '--approval-mode',
                'field': 'permissions',
                'count': 2,
                'convertible': false,
              },
            ],
          },
          'codex-p': {
            'settings': {'applied': false, 'reason': 'agent-config'},
            'edited': false,
            'fingerprint': fingerprint,
            'managedArguments': <Json>[],
          },
        },
        'retainedEdits': [
          {
            'id': 'builtin:codex',
            'name': 'Codex',
            'runtimeKind': 'codex',
            'reason': 'not-detected',
          },
          {
            'id': 'builtin:claude-code',
            'name': 'Claude Code',
            'runtimeKind': 'claude-code',
            'reason': 'over-limit',
          },
        ],
        'models': {
          'claude-code': ['default', 'opus', 'sonnet'],
        },
      };
      expect(RuntimeListResult.fromJson(wire).toJson(), wire);
      expect(
        () => RuntimeListResult.fromJson({...wire, 'generation': 0}),
        _invalid(),
      );
    });

    test('run settings have distinct applied and not-applied event shapes', () {
      for (final wire in <Json>[
        {
          'kind': 'settings',
          'applied': true,
          'level': 'acceptEdits',
          'inPlaceOf': 'approveForMe',
          'model': 'opus',
          'effort': 'high',
          'appliedBy': 'commandLine',
          'fingerprint': fingerprint,
        },
        {
          'kind': 'settings',
          'applied': false,
          'reason': 'adapter-unqualified',
          'adapterVersion': '0.80.0',
          'fingerprint': fingerprint,
        },
      ]) {
        expect(AgentEvent.fromJson(wire).toJson(), wire);
        expect(
          () => AgentEvent.fromJson({...wire, 'fingerprint': 'bad'}),
          throwsFormatException,
        );
      }
    });

    test('settings refusals keep their distinct reasons on the wire', () {
      expect(ErrorCode.settingsUnqualified, 'settings-unqualified');
      expect(
        ErrorCode.settingsVersionUnsupported,
        'settings-version-unsupported',
      );
      expect(ErrorCode.settingsNotApplied, 'settings-not-applied');
    });
  });

  group('per-kind runtime defaults', () {
    test('wire names the kind and preserves the last known profile name', () {
      final wire = {
        'generation': 1,
        'level': 'fullAccess',
        'statuses': <String, Json>{},
        'retainedEdits': <Json>[],
        'models': <String, List<String>>{},
        'profiles': <Json>[],
        'defaults': [
          {
            'runtimeKind': 'claude-code',
            'profileId': 'stored-id',
            'profileName': 'Last known name',
            'available': false,
            'reason': 'Claude Code profile is missing',
          },
          {'runtimeKind': 'codex', 'available': false},
        ],
      };
      final result = RuntimeListResult.fromJson(wire);
      expect(result.defaults.first.profileName, 'Last known name');
      expect(result.defaults.last.profileId, isNull);
      expect(result.toJson(), wire);
    });

    test('setting a default requires a runtime kind on the wire', () {
      expect(() => RuntimeSetDefaultParams.fromJson({'id': 'p'}), _invalid());
      expect(
        RuntimeSetDefaultParams.fromJson({'id': 'p', 'runtimeKind': 'codex'})
            .toJson(),
        {'id': 'p', 'runtimeKind': 'codex'},
      );
    });

    test('old peers cannot negotiate the profile settings wire format', () {
      expect(protocolVersions.min, 5);
      expect(protocolVersions.max, 5);
    });

    test('protocol: Largest list', () {
      const flags = {
        '--approval-mode': 'permissions',
        '--auto-approve': 'permissions',
        '--plan-yolo': 'permissions',
        '--model': 'model',
        '--provider': 'model',
        '--preset': 'model',
        '--thinking': 'reasoningEffort',
      };
      // A v10 runtime_profile row: its stored args_json predates the save
      // refusal for managed flags. This goes through list decoding, not save.
      const legacyRow = {
        'runtime_kind': 'omp',
        'args_json':
            '["--mode","rpc","--approval-mode=always-ask",'
            '"--auto-approve","--plan-yolo","--model","old",'
            '"--provider","old","--preset","old","--thinking=high"]',
        'env_json': '{}',
      };
      final legacyArgs = (jsonDecode(legacyRow['args_json']!) as List)
          .cast<String>();
      final legacyEnv = jsonDecode(legacyRow['env_json']!) as Json;
      int size(Object wire) => utf8.encode(jsonEncode(wire)).length;

      Json profileAtLimit(int index, {String? builtinKind}) {
        final baseArgs = switch (builtinKind) {
          'claude-code' => ['x' * maxProfileArgBytes],
          'codex' => ['app-server'],
          'omp' => ['--mode', 'rpc'],
          _ => const <String>[],
        };
        final args = List.filled(maxProfileArgs - baseArgs.length, '');
        if (builtinKind == null) args.setAll(0, legacyArgs);
        final wire = {
          'id': builtinKind == null
              ? '${index.toString().padLeft(2, '0')}${'\u0001' * 126}'
              : 'builtin:$builtinKind',
          'name': '\u0001' * 256,
          'runtimeKind': builtinKind ?? legacyRow['runtime_kind']!,
          'executable': builtinKind == null ? 'omp' : 'x' * maxProfileArgBytes,
          'args': args,
          'env': legacyEnv,
          if (builtinKind != null) 'baseArgs': baseArgs,
          if (builtinKind == 'claude-code') ...{
            'program': 'claude',
            'model': 'opus',
            'reasoningEffort': 'xhigh',
            'permissions': 'fullAccess',
          },
        };
        final limit = maxProfileBytes - (builtinKind == null ? 0 : 256);
        var remaining = limit - size(wire);
        for (var i = args.length - 1; remaining > 0; i--) {
          final length = remaining > maxProfileArgBytes
              ? maxProfileArgBytes
              : remaining;
          args[i] = 'a' * length;
          remaining -= length;
        }
        expect(size(wire), limit);
        return wire;
      }

      Json status(Json profile) => {
        'settings': profile['runtimeKind'] == 'codex'
            ? {'applied': false, 'reason': 'agent-config'}
            : {
                'applied': true,
                'level': profile['runtimeKind'] == 'omp'
                    ? 'acceptEdits'
                    : 'fullAccess',
                if (profile['runtimeKind'] == 'omp')
                  'inPlaceOf': 'approveForMe',
                'nativeMode': profile['runtimeKind'] == 'omp'
                    ? 'write'
                    : 'bypassPermissions',
                'appliedBy': profile['runtimeKind'] == 'omp'
                    ? 'commandLine'
                    : 'confirmed',
              },
        'edited': (profile['id'] as String).startsWith('builtin:'),
        'fingerprint': 'f' * 64,
        'managedArguments': [
          if (!(profile['id'] as String).startsWith('builtin:'))
            for (final flag in flags.entries)
              {
                'flag': flag.key,
                'field': flag.value,
                'count': 1,
                'convertible':
                    flag.key != '--plan-yolo' &&
                    flag.key != '--provider' &&
                    flag.key != '--preset',
              },
        ],
      };

      final profiles = [
        for (var i = 0; i < 64; i++) profileAtLimit(i),
        for (final kind in supportedRuntimeKinds)
          profileAtLimit(0, builtinKind: kind),
      ];
      final wire = {
        'generation': 1,
        'level': 'approveForMe',
        'profiles': profiles,
        'defaults': [
          for (final (index, kind) in supportedRuntimeKinds.indexed)
            RuntimeDefault(
              runtimeKind: kind,
              profileId: profiles[64 + index]['id']! as String,
              profileName: profiles[64 + index]['name']! as String,
              available: true,
            ).toJson(),
        ],
        'statuses': {
          for (final profile in profiles)
            profile['id']! as String: status(profile),
        },
        'retainedEdits': <Json>[],
        'models': {
          'claude-code': [
            for (var i = 0; i < 32; i++)
              '${i.toString().padLeft(2, '0')}${'\\' * 254}',
          ],
        },
      };
      final reply = {'jsonrpc': '2.0', 'id': 42, 'result': wire};
      final encoded = jsonEncode(reply);
      expect(utf8.encode(encoded).length, lessThanOrEqualTo(maxControlMessage));
      final decoded = jsonDecode(encoded) as Json;
      expect(
        RuntimeListResult.fromJson(decoded['result']! as Json).toJson(),
        wire,
      );
    });
  });

  test('typed round-trip of every runtime and agent method result and notification', () {
    void round(Json wire, Json Function(Json) parse) =>
        expect(parse(jsonDecode(jsonEncode(wire)) as Json), wire);
    round(_profile.toJson(), (j) => RuntimeProfile.fromJson(j).toJson());
    round(
      const RuntimeListResult(
        profiles: [_profile],
        defaults: [
          RuntimeDefault(
            runtimeKind: 'claude',
            profileId: 'p',
            available: false,
            reason: 'missing',
          ),
        ],
      ).toJson(),
      (j) => RuntimeListResult.fromJson(j).toJson(),
    );
    round(
      const RuntimeSaveParams(_profile).toJson(),
      (j) => RuntimeSaveParams.fromJson(j).toJson(),
    );
    round(
      const RuntimeRemoveParams('p').toJson(),
      (j) => RuntimeRemoveParams.fromJson(j).toJson(),
    );
    round(
      const RuntimeSetDefaultParams('p', 'claude').toJson(),
      (j) => RuntimeSetDefaultParams.fromJson(j).toJson(),
    );
    round(
      const EmptyParams().toJson(),
      (j) => EmptyParams.fromJson(j).toJson(),
    );
    round(
      const EmptyResult().toJson(),
      (j) => EmptyResult.fromJson(j).toJson(),
    );
    round(
      const AgentStartParams(workspaceId: 'w', runtimeProfileId: 'p').toJson(),
      (j) => AgentStartParams.fromJson(j).toJson(),
    );
    const adapter = AgentAdapter(name: 'claude', version: '1');
    round(
      const AgentStartResult(
        sessionId: 's',
        eventChannel: 1,
        adapter: adapter,
        capabilities: ['prompt', 'load'],
      ).toJson(),
      (j) => AgentStartResult.fromJson(j).toJson(),
    );
    round(
      const AgentContinueResult(
        eventChannel: 2,
        adapter: adapter,
        capabilities: ['resume'],
        mode: AgentContinueMode.resume,
      ).toJson(),
      (j) => AgentContinueResult.fromJson(j).toJson(),
    );
    // These methods deliberately share the exact same session-id wire shape.
    for (final method in [
      Method.agentContinue,
      Method.agentAttach,
      Method.agentStop,
      Method.agentClose,
      Method.agentRelease,
    ]) {
      round(
        const AgentSessionParams('s').toJson(),
        (j) => AgentSessionParams.fromJson(j).toJson(),
      );
      expect(requests, contains(method));
    }
    round(
      const AgentPromptParams(sessionId: 's', text: 'hello\n值').toJson(),
      (j) => AgentPromptParams.fromJson(j).toJson(),
    );
    round(
      const AgentPermissionReplyParams(
        sessionId: 's',
        requestId: 'r',
        optionId: 'o',
      ).toJson(),
      (j) => AgentPermissionReplyParams.fromJson(j).toJson(),
    );
    round(
      const AgentRecordsParams(['s', 'unknown']).toJson(),
      (j) => AgentRecordsParams.fromJson(j).toJson(),
    );
    round(
      const AgentRecordsResult({
        's': AgentRecord(
          known: true,
          targetPath: '/a',
          adapterVersion: '1',
          workspaceAvailable: true,
        ),
        'unknown': AgentRecord(known: false, workspaceAvailable: false),
      }).toJson(),
      (j) => AgentRecordsResult.fromJson(j).toJson(),
    );
    round(
      const AgentStateParams(
        sessionId: 's',
        seq: 2,
        state: AgentState.waitingApproval,
      ).toJson(),
      (j) => AgentStateParams.fromJson(j).toJson(),
    );
    round(
      AgentPermissionRequestedParams(
        sessionId: 's',
        requestId: 'r',
        title: 'Read',
        options: const [
          AgentPermissionOption(
            optionId: 'o',
            name: 'Allow',
            kind: 'allow_once',
          ),
        ],
        preview: 'diff',
      ).toJson(),
      (j) => AgentPermissionRequestedParams.fromJson(j).toJson(),
    );
    round(
      const AgentPermissionResolvedParams(
        sessionId: 's',
        requestId: 'r',
        outcome: AgentPermissionOutcome.selected,
        optionId: 'o',
      ).toJson(),
      (j) => AgentPermissionResolvedParams.fromJson(j).toJson(),
    );
    for (final outcome in AgentStopOutcome.values) {
      round(
        AgentStopResultParams(
          sessionId: 's',
          outcome: outcome,
          late: true,
          stopReason: 'refusal',
          message: 'error',
        ).toJson(),
        (j) => AgentStopResultParams.fromJson(j).toJson(),
      );
    }
    round(
      const AgentTurnEndedParams(
        sessionId: 's',
        stopReason: 'refusal',
        error: 'auth-required',
        message: 'sign in',
        nativeCode: -9876,
        nativeMessage: 'synthetic native error',
        nativeMessageTruncated: true,
      ).toJson(),
      (j) => AgentTurnEndedParams.fromJson(j).toJson(),
    );
    round(
      const AgentExitedParams(
        sessionId: 's',
        reason: AgentExitReason.failed,
        eventCount: 17,
        status: 1,
        error: 'resume-unavailable',
        resumeReason: 'adapter-error',
        message: 'lost',
      ).toJson(),
      (j) => AgentExitedParams.fromJson(j).toJson(),
    );
    round(
      const AgentCloseFailedParams(
        sessionId: 's',
        reason: 'cleanup-unresolved',
        message: 'pending',
      ).toJson(),
      (j) => AgentCloseFailedParams.fromJson(j).toJson(),
    );
  });

  test(
    'agent exit requires a nonnegative final event count and preserves it',
    () {
      final wire = <String, Object?>{
        'sessionId': 's',
        'reason': 'failed',
        'status': 1,
        'eventCount': 17,
      };
      expect(AgentExitedParams.fromJson(wire).toJson()['eventCount'], 17);
      for (final invalid in <Object?>[null, -1, 1.5, '17']) {
        expect(
          () => AgentExitedParams.fromJson({...wire, 'eventCount': invalid}),
          throwsA(isA<RpcException>()),
        );
      }
      final missing = Map<String, Object?>.of(wire)..remove('eventCount');
      expect(
        () => AgentExitedParams.fromJson(missing),
        throwsA(isA<RpcException>()),
      );
    },
  );

  test('new error codes preserve structured data and reserved reason', () {
    final reasons = {
      ErrorCode.unknownSession: 'unknown-session',
      ErrorCode.unknownRequest: 'unknown-request',
      ErrorCode.turnRunning: 'turn-running',
      ErrorCode.noRuntimeProfile: 'no-runtime-profile',
      ErrorCode.readOnlyProfile: 'read-only-profile',
      ErrorCode.invalidProfile: 'invalid-profile',
      ErrorCode.adapterStartFailed: 'adapter-start-failed',
      ErrorCode.adapterProtocol: 'adapter-protocol',
      ErrorCode.authRequired: 'auth-required',
      ErrorCode.resumeUnavailable: 'resume-unavailable',
      ErrorCode.workspaceRequired: 'workspace-required',
    };
    reasons.forEach((reason, wire) {
      expect(reason, wire);
      final back = RpcException.fromJson(
        RpcException(reason, 'm', {'detail': 'x'}).toJson(),
      );
      expect(back.reason, wire);
      expect(back.data, {'detail': 'x'});
    });
    final start = RpcException.fromJson(
      adapterStartFailed('initialize', 'exit 1').toJson(),
    );
    expect(start.data, {'stage': 'initialize', 'detail': 'exit 1'});
    final resume = RpcException.fromJson(
      resumeUnavailable('not-qualified', detail: 'v2').toJson(),
    );
    expect(resume.reason, ErrorCode.resumeUnavailable);
    expect(resume.data, {'resumeReason': 'not-qualified', 'detail': 'v2'});
  });

  test('records max128ids and prompt max256KiB', () {
    expect(
      AgentRecordsParams.fromJson({'sessionIds': List.filled(128, 's')})
          .sessionIds,
      hasLength(128),
    );
    expect(
      () => AgentRecordsParams.fromJson({'sessionIds': List.filled(129, 's')}),
      _invalid(),
    );
    expect(
      AgentPromptParams.fromJson({'sessionId': 's', 'text': 'a' * (256 * 1024)})
          .text
          .length,
      256 * 1024,
    );
    expect(
      () => AgentPromptParams.fromJson({
        'sessionId': 's',
        'text': '😀' * (64 * 1024 + 1),
      }),
      _invalid(),
    );
  });

  Matcher draftRefusal(String reason) =>
      throwsA(isA<RpcException>().having((e) => e.reason, 'reason', reason));

  test('draft one byte past 256 KiB encoded refused draft-too-large', () {
    Json save(String text) => {'sessionId': 's', 'text': text, 'revision': 1};
    // Plain bytes: the bound itself passes, one more is refused.
    expect(
      AgentDraftSaveParams.fromJson(save('a' * maxDraftBytes)).text,
      hasLength(maxDraftBytes),
    );
    expect(
      () => AgentDraftSaveParams.fromJson(save('a' * (maxDraftBytes + 1))),
      draftRefusal(ErrorCode.draftTooLarge),
    );
    // Escaping is counted: a quote encodes to two bytes, a control
    // character to six, so 131072 quotes fill the bound exactly.
    expect(
      AgentDraftSaveParams.fromJson(save('"' * (maxDraftBytes ~/ 2))).text,
      hasLength(maxDraftBytes ~/ 2),
    );
    expect(
      () =>
          AgentDraftSaveParams.fromJson(save('${'"' * (maxDraftBytes ~/ 2)}a')),
      draftRefusal(ErrorCode.draftTooLarge),
    );
    expect(
      () => AgentDraftSaveParams.fromJson(save('\u0001' * 43691)),
      draftRefusal(ErrorCode.draftTooLarge),
    );
    // UTF-8 is counted: a 4-byte emoji is two UTF-16 units.
    expect(
      AgentDraftSaveParams.fromJson(save('😀' * (maxDraftBytes ~/ 4))).text,
      isNotEmpty,
    );
    expect(
      () => AgentDraftSaveParams.fromJson(
        save('${'😀' * (maxDraftBytes ~/ 4)}a'),
      ),
      draftRefusal(ErrorCode.draftTooLarge),
    );
    expect(jsonStringContentBytes('a"\n\u0001é😀'), 1 + 2 + 2 + 6 + 2 + 4);
  });

  test('draft messages round-trip; the prompt carries the draft fields', () {
    Json rt(Json j) => jsonDecode(jsonEncode(j)) as Json;
    final save = const AgentDraftSaveParams(
      sessionId: 's',
      text: 'check the tests',
      revision: 7,
    ).toJson();
    expect(AgentDraftSaveParams.fromJson(rt(save)).toJson(), save);
    expect(
      AgentDraftSaveResult.fromJson(rt(const AgentDraftSaveResult(7).toJson()))
          .revision,
      7,
    );
    expect(
      AgentDraftLoadResult.fromJson(
        rt(const AgentDraftLoadResult(revision: 3, text: 'x').toJson()),
      ).text,
      'x',
    );
    expect(
      AgentDraftLoadResult.fromJson(
        rt(const AgentDraftLoadResult(revision: 0).toJson()),
      ).text,
      isNull,
    );
    expect(
      () => AgentDraftSaveParams.fromJson({
        'sessionId': 's',
        'text': 'x',
        'revision': -1,
      }),
      _invalid(),
    );
    final send = AgentPromptParams.fromJson({
      'sessionId': 's',
      'text': 'go',
      'draftRevision': 4,
      'draftSynced': true,
    });
    expect(send.draftRevision, 4);
    expect(send.draftSynced, isTrue);
    final retry = AgentPromptParams.fromJson({'sessionId': 's', 'text': 'go'});
    expect(retry.draftRevision, isNull);
    expect(retry.toJson(), {'sessionId': 's', 'text': 'go'});
    final stale = RpcException(ErrorCode.staleRevision, 'stale', {
      'storedRevision': 500,
    });
    expect(storedRevisionOf(RpcException.fromJson(stale.toJson())), 500);
  });

  test(
    'permission request clamps UTF8 title options names preview with marker',
    () {
      final wire = AgentPermissionRequestedParams(
        sessionId: 's',
        requestId: 'r',
        title: '😀' * 2048,
        preview: '值' * 10000,
        options: [
          for (var i = 0; i < 20; i++)
            AgentPermissionOption(
              optionId: '$i',
              name: '😀' * 100,
              kind: 'allow_once',
            ),
        ],
      ).toJson();
      final parsed = AgentPermissionRequestedParams.fromJson(wire);
      expect(utf8.encode(parsed.title).length, lessThanOrEqualTo(4096));
      expect(utf8.encode(parsed.preview!).length, lessThanOrEqualTo(16384));
      expect(parsed.options, hasLength(16));
      expect(
        parsed.options.every((o) => utf8.encode(o.name).length <= 256),
        isTrue,
      );
      expect(parsed.truncated, isTrue);
      expect(
        utf8.encode(jsonEncode(wire)).length,
        lessThanOrEqualTo(64 * 1024),
      );
    },
  );

  test('permission encoded notification cap counts escaping and preserves identifiers', () {
    final request = AgentPermissionRequestedParams(
      sessionId: 's',
      requestId: 'r',
      title: '\u0000' * 4096,
      preview: '\u0000' * 16384,
      options: [
        for (var i = 0; i < 16; i++)
          AgentPermissionOption(
            optionId: 'o$i',
            name: '\u0000' * 256,
            kind: 'allow_once',
          ),
      ],
    );
    expect(
      utf8.encode(jsonEncode(request.toJson())).length,
      lessThanOrEqualTo(64 * 1024),
    );
    expect(request.truncated, isTrue);
    expect(request.options.map((o) => o.optionId), [
      for (var i = 0; i < 16; i++) 'o$i',
    ]);
    expect(request.requestId, 'r');
  });

  test('permission position survives the control size cap without changing option IDs', () {
    final request = AgentPermissionRequestedParams.fromJson({
      'sessionId': 's',
      'requestId': 'r',
      'title': '\u0000' * 4096,
      'preview': '\u0000' * 16384,
      'options': [
        for (var i = 0; i < 16; i++)
          {'optionId': 'o$i', 'kind': 'allow_once', 'name': '\u0000' * 256},
      ],
      'afterEventCount': 12345678901234,
    });
    final wire = request.toJson();
    expect(wire['afterEventCount'], 12345678901234);
    expect(utf8.encode(jsonEncode(wire)).length, lessThanOrEqualTo(64 * 1024));
    expect(request.options.map((o) => o.optionId), [
      for (var i = 0; i < 16; i++) 'o$i',
    ]);
    for (final invalid in <Object?>[null, -1, 0.5, '13']) {
      final parsed = AgentPermissionRequestedParams.fromJson({
        ...wire,
        'afterEventCount': invalid,
      });
      expect(parsed.requestId, 'r');
      expect(parsed.options.first.optionId, 'o0');
      expect(parsed.toJson(), isNot(contains('afterEventCount')));
    }
  });

  test('permission opaque identifiers remain exact; unrepresentable encoded metadata is refused', () {
    const optionId = 'opaque/"值\u0000';
    const kind = 'vendor/"许可';
    final request = AgentPermissionRequestedParams(
      sessionId: 's',
      requestId: 'r',
      title: 'Read',
      options: const [
        AgentPermissionOption(optionId: optionId, name: 'Allow', kind: kind),
      ],
    );
    final back = AgentPermissionRequestedParams.fromJson(
      jsonDecode(jsonEncode(request.toJson())) as Json,
    );
    expect(back.options.single.optionId, optionId);
    expect(back.options.single.kind, kind);
    expect(back.truncated, isFalse);
    expect(
      () => AgentPermissionRequestedParams(
        sessionId: 's',
        requestId: 'r',
        title: '',
        options: [
          AgentPermissionOption(
            optionId: '\u0000' * (12 * 1024),
            name: '',
            kind: kind,
          ),
        ],
      ),
      throwsA(
        isA<RpcException>()
            .having((e) => e.reason, 'reason', ErrorCode.invalidParams)
            .having((e) => e.message, 'message', contains('64 KiB')),
      ),
    );
  });

  test(
    'runtime profile uses shell bounds and requires runtimeKind without cwd',
    () {
      expect(_profile.toJson().containsKey('cwd'), isFalse);
      expect(
        () => RuntimeProfile.fromJson(
          {..._profile.toJson()}..remove('runtimeKind'),
        ),
        _invalid(),
      );
      for (final patch in <Json>[
        {'args': List.filled(257, '')},
        {
          'args': ['a' * 4097],
        },
        {
          'env': {for (var i = 0; i < 129; i++) '$i': ''},
        },
        {'name': 'a' * (12 * 1024)},
      ]) {
        expect(
          () => RuntimeProfile.fromJson({..._profile.toJson(), ...patch}),
          _invalid(),
        );
      }
    },
  );

  test(
    'runtime and agent methods dispatch when both advertise agent',
    () async {
      final (desktop, host) = connectedPair(
        capabilitiesA: {Capability.agent},
        capabilitiesB: {Capability.agent},
        onRequestB: (m, p) => {'method': m},
      );
      await desktop.hello();
      for (final method in requests.keys) {
        expect(await desktop.request(method, {}), {'method': method});
      }
      await desktop.close();
      await host.close();
    },
  );

  test('agent methods fail method-not-available; terminal and workbench keep working', () async {
    for (final absentAtHost in [true, false]) {
      final common = {
        Capability.terminal,
        Capability.workbench,
        Capability.projectFrame,
      };
      final (desktop, host) = connectedPair(
        capabilitiesA: {...common, if (absentAtHost) Capability.agent},
        capabilitiesB: {...common, if (!absentAtHost) Capability.agent},
        onRequestB: (m, p) => {'method': m},
      );
      await desktop.hello();
      for (final method in requests.keys) {
        await expectLater(
          desktop.request(method, {}),
          throwsA(
            isA<RpcException>().having(
              (e) => e.reason,
              'reason',
              ErrorCode.methodNotAvailable,
            ),
          ),
        );
      }
      for (final method in [Method.terminalOpen, Method.workbenchLoad]) {
        expect(await desktop.request(method, {}), {'method': method});
      }
      await desktop.close();
      await host.close();
    }
  });
}
