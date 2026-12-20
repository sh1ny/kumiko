import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:host_protocol/host_protocol.dart';
import 'package:process_containment/process_containment.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'support/harness.dart';
import 'support/agent_support.dart';
import 'support/terminal_support.dart';

RuntimeProfile user(
  String id, {
  String executable = 'node',
  List<String> args = const [],
  Map<String, String> env = const {},
  String kind = 'claude-code',
}) => RuntimeProfile(
  id: id,
  name: 'User $id',
  runtimeKind: kind,
  executable: executable,
  args: args,
  env: env,
);

void main() {
  setUpAll(buildTestHost);
  late Directory profile;
  late Directory bin;
  setUp(() {
    profile = tempDir('runtime_profile_');
    bin = tempDir('runtime_bin_');
  });
  tearDown(() async {
    await deleteTree(bin);
    await deleteTree(profile);
  });
  Future<Desktop> start({bool agent = true, Directory? search}) async {
    final d = await Desktop.start(
      profile,
      capabilities: {...testCapabilities, if (agent) Capability.agent},
      environment: {
        'KUMIKO_TEST_RUNTIME_PATH': (search ?? bin).path,
        'KUMIKO_TEST_SHELL_PATH': '',
      },
    );
    addTearDown(d.dispose);
    await d.waitState();
    return d;
  }

  Future<void> restart(Desktop d) async {
    await d.session.quit();
    await d.restart();
    await d.waitState();
  }

  Future<RuntimeListResult> list(Desktop d) async => RuntimeListResult.fromJson(
    (await d.connection.request(Method.runtimeList, const EmptyParams()))
        as Json,
  );
  Future<RuntimeListResult> snapshot(
    Desktop d,
    String method,
    Object args,
  ) async => RuntimeListResult.fromJson(
    (await d.connection.request(method, args)) as Json,
  );

  Future<RuntimeListResult> save(
    Desktop d,
    RuntimeProfile p, {
    bool makeDefault = false,
  }) => snapshot(
    d,
    Method.runtimeSave,
    RuntimeSaveParams(p, makeDefault: makeDefault),
  );

  Future<RuntimeListResult> reset(Desktop d, String id) =>
      snapshot(d, Method.runtimeReset, RuntimeResetParams(id));

  Future<RuntimeListResult> setLevel(Desktop d, PermissionLevel level) =>
      snapshot(d, Method.runtimeSetLevel, RuntimeSetLevelParams(level));

  RuntimeProfile entry(RuntimeListResult result, String id) =>
      result.profiles.singleWhere((p) => p.id == id);

  RuntimeProfile edited(
    RuntimeProfile p, {
    String? name,
    String? executable,
    List<String>? baseArgs,
    List<String>? args,
    Map<String, String>? env,
    String? program,
    String? model,
    ReasoningEffort? effort,
    PermissionLevel? permissions,
  }) => RuntimeProfile(
    id: p.id,
    name: name ?? p.name,
    runtimeKind: p.runtimeKind,
    executable: executable ?? p.executable,
    baseArgs: baseArgs ?? p.baseArgs,
    args: args ?? p.args,
    env: env ?? p.env,
    program: program ?? p.program,
    model: model ?? p.model,
    reasoningEffort: effort ?? p.reasoningEffort,
    permissions: permissions ?? p.permissions,
  );

  Future<void> remove(Desktop d, String id) async {
    await d.connection.request(Method.runtimeRemove, RuntimeRemoveParams(id));
  }

  Future<void> setDefault(
    Desktop d,
    String id, [
    String kind = 'claude-code',
  ]) async {
    await d.connection.request(
      Method.runtimeSetDefault,
      RuntimeSetDefaultParams(id, kind),
    );
  }

  List<Map<String, Object?>> rows(String table) {
    final db = sqlite3.open(
      joinPath(profile.path, 'kumiko.db'),
      mode: OpenMode.readOnly,
    );
    try {
      return [
        for (final row in db.select('SELECT * FROM $table ORDER BY rowid'))
          Map.of(row),
      ];
    } finally {
      db.close();
    }
  }

  Matcher code(String reason) =>
      throwsA(isA<RpcException>().having((e) => e.reason, 'reason', reason));
  void install() {
    final node = File(
      joinPath(bin.path, Platform.isWindows ? 'node.exe' : 'node'),
    )..writeAsStringSync('');
    final script = File(
      '${bin.path}/node_modules/@agentclientprotocol/claude-agent-acp/dist/index.js',
    )..createSync(recursive: true);
    if (Platform.isWindows) {
      File(joinPath(bin.path, 'claude-agent-acp.cmd')).writeAsStringSync('');
    } else {
      chmodPath(node.path, 0x1c0);
      Link(joinPath(bin.path, 'claude-agent-acp')).createSync(script.path);
    }
  }

  File installNative(String kind, {Directory? into}) {
    final path = joinPath(
      (into ?? bin).path,
      Platform.isWindows ? '$kind.exe' : kind,
    );
    final file = File(path)..writeAsStringSync('');
    if (!Platform.isWindows) chmodPath(path, 0x1c0);
    return file;
  }

  test("a profile's executable and args reach the adapter unchanged (fixture agent reports its argv)", () async {
    final d = await start();
    final w = await d.openWorkspace(bin.path);
    const args = [
      '-y',
      '@agentclientprotocol/claude-agent-acp@0.99.1',
      '',
      '--setting="a b"',
    ];
    final report = await saveAgentFixture(
      d,
      bin,
      args: args,
      script: {'reportLaunch': true},
    );
    final saved = (await list(d)).profiles.single;
    final a = AgentPeer(d);
    await a.start(w.workspace.id, runtime: saved.id);
    await a.attach();
    final launch = await waitFixture(report, (p) => p.containsKey('argv'));
    expect(launch['argv'], saved.args);
    expect(
      File(launch['executable'] as String).absolute.path,
      File(saved.executable).absolute.path,
    );
    expect((launch['argv'] as List).skip(4), args);
    expect(saved.executable.toLowerCase(), isNot(endsWith('.cmd')));
    await a.close();
  });
  test("profile env override reaches only its own sessions, not a terminal or another profile's session", () async {
    final d = await start();
    final w = await d.openWorkspace(bin.path);
    const key = 'KUMIKO_PROFILE_ENV_CANARY';
    final p = await saveAgentFixture(
      d,
      bin,
      id: 'p',
      script: {
        'reportLaunch': true,
        'reportEnv': [key],
      },
      env: {key: 'debug'},
    );
    final q = await saveAgentFixture(
      d,
      bin,
      id: 'q',
      script: {
        'reportLaunch': true,
        'reportEnv': [key],
      },
    );
    final a = AgentPeer(d);
    final b = AgentPeer(d);
    await a.start(w.workspace.id, runtime: 'p');
    await b.start(w.workspace.id, runtime: 'q');
    await a.attach();
    await b.attach();
    expect((await waitFixture(p, (p) => p.containsKey('env')))['env'], {
      key: 'debug',
    });
    expect((await waitFixture(q, (p) => p.containsKey('env')))['env'], isEmpty);
    await d.saveFixtureProfile(cwd: bin.path);
    final terminal = await d.openTerminal('fixture');
    await terminal.waitForText('READY;');
    await terminal.send('env $key');
    // The fixture emits ENV:<name>=<base64>;, not the NAME:<value>;
    // shape accepted by decodedToken. Wait for the complete response so a
    // split PTY read cannot be mistaken for a missing environment value.
    final response = RegExp('ENV:${RegExp.escape(key)}=([^;]*);');
    await eventually(
      () => response.hasMatch(terminal.text),
      reason: 'terminal did not report the complete environment response',
    );
    final value = response.firstMatch(terminal.text)!.group(1)!;
    expect(utf8.decode(base64.decode(value)), '-');
    await terminal.close();
    await terminal.waitExited();
    await a.close();
    await b.close();
  });

  test('runtimes: Adapter not installed', () async {
    final d = await start();
    final result = await list(d);
    expect(result.profiles, isEmpty);
    expect(
      result.defaults.map((entry) => entry.runtimeKind),
      supportedRuntimeKinds,
    );
    for (final entry in result.defaults) {
      expect(entry.available, isFalse);
      expect(entry.profileId, isNull);
      expect(entry.reason, contains('or add a runtime profile'));
    }
  });
  test('saved profile survives a host restart unchanged', () async {
    final d = await start();
    final p = user(
      'u',
      args: ['', '--setting="a b"'],
      env: {'ANTHROPIC_LOG': 'debug'},
    );
    await save(d, p);
    expect((await list(d)).defaultFor('claude-code')?.profileId, 'u');
    await restart(d);
    expect((await list(d)).profiles.single.toJson(), p.toJson());
    expect(
      rows('runtime_profile').single['args_json'],
      '["","--setting=\\"a b\\""]',
    );
    final created = rows('runtime_profile').single['created_at'];
    await save(d, user('u', executable: '/absolute/node', args: ['edited']));
    expect(rows('runtime_profile').single['created_at'], created);
    await restart(d);
    expect((await list(d)).profiles.single.args, ['edited']);
    await remove(d, 'u');
    expect((await list(d)).profiles, isEmpty);
  });
  test('save refused invalid-profile leaves the store unchanged', () async {
    final d = await start();
    await save(d, user('kept'));
    final before = rows('runtime_profile');
    for (final p in [
      user('bad', executable: ''),
      user('bad', env: {'A=B': 'x'}),
      user('bad', env: {'': 'x'}),
      user('bad', kind: ''),
    ]) {
      await expectLater(save(d, p), code(ErrorCode.invalidProfile));
      expect(rows('runtime_profile'), before);
    }
  });
  test('with no stored default the detected built-in is the default', () async {
    install();
    final d = await start();
    await save(d, user('u'));
    final result = await list(d);
    expect(result.profiles.first.isBuiltin, isTrue);
    expect(result.profiles.last.id, 'u');
    final entry = result.defaultFor('claude-code')!;
    expect(entry.profileId, result.profiles.first.id);
    expect(entry.available, isTrue);
    expect(entry.reason, isNull);
    expect(rows('runtime_profile').map((r) => r['id']), ['u']);
    expect(rows('runtime_default').single['profile_id'], entry.profileId);
  });
  test('runtimes: Built-in profile cannot be edited', () async {
    install();
    final d = await start();
    final p = (await list(d)).profiles.single;
    final changed = await save(d, edited(p, model: 'opus'));
    final before = rows('runtime_builtin_edit');
    await expectLater(
      save(d, edited(p, baseArgs: ['--help'])),
      code(ErrorCode.builtinBaseReadOnly),
    );
    await expectLater(remove(d, p.id), code(ErrorCode.readOnlyProfile));
    expect((await list(d)).toJson(), changed.toJson());
    expect(rows('runtime_builtin_edit'), before);
  });

  test('runtimes: Built-in profile edited', () async {
    install();
    final d = await start();
    final p = (await list(d)).profiles.single;
    final changed = await save(d, edited(p, args: ['--debug'], model: 'opus'));
    final saved = changed.profiles.single;
    expect(saved.executable, p.executable);
    expect(saved.baseArgs, [endsWith('index.js')]);
    expect(saved.baseArgs, p.baseArgs);
    expect(saved.args, ['--debug']);
    expect(saved.model, 'opus');
    expect(changed.statuses[p.id]?.edited, isTrue);
    expect(
      jsonDecode(rows('runtime_builtin_edit').single['edits_json']! as String),
      {
        'args': ['--debug'],
        'model': 'opus',
      },
    );
    expect(rows('runtime_profile'), isEmpty);
  });

  for (final builtinDefault in [true, false]) {
    final label = builtinDefault ? 'built-in default' : 'user profile default';
    test(
      'runtimes: Saving all detected values clears the edits ($label)',
      () async {
        final installed = installNative('codex');
        final d = await start();
        final p = (await list(d)).profiles.single;
        final chosen = builtinDefault
            ? p
            : user(
                'custom',
                executable: Platform.resolvedExecutable,
                kind: 'codex',
              );
        if (!builtinDefault) await save(d, chosen, makeDefault: true);
        final changed = await save(
          d,
          edited(p, name: 'Codex work', model: 'custom'),
        );
        expect(changed.statuses[p.id]?.edited, isTrue);

        final restored = await save(d, p);
        expect(entry(restored, p.id).toJson(), p.toJson());
        expect(restored.statuses[p.id]?.edited, isFalse);
        expect(restored.generation, greaterThan(changed.generation));
        final storedDefault = rows('runtime_default')
            .singleWhere((row) => row['runtime_kind'] == 'codex');

        await d.session.quit();
        installed.deleteSync();
        await d.restart();
        await d.waitState();
        final missing = await list(d);
        expect(missing.profiles.map((profile) => profile.id), [
          if (!builtinDefault) chosen.id,
        ]);
        expect(missing.retainedEdits, isEmpty);
        expect(rows('runtime_builtin_edit'), isEmpty);
        final defaultEntry = missing.defaultFor('codex');
        expect(defaultEntry?.profileId, chosen.id);
        expect(defaultEntry?.profileName, chosen.name);
        expect(defaultEntry?.available, !builtinDefault);
        expect(
          rows('runtime_default')
              .singleWhere((row) => row['runtime_kind'] == 'codex'),
          storedDefault,
        );
      },
    );
  }

  test('runtimes: Reset', () async {
    install();
    final d = await start();
    final p = (await list(d)).profiles.single;
    final changed = await save(d, edited(p, model: 'opus'));
    final cleared = await reset(d, p.id);
    expect(cleared.profiles.single.toJson(), p.toJson());
    expect(cleared.statuses[p.id]?.edited, isFalse);
    expect(cleared.generation, greaterThan(changed.generation));
    expect(rows('runtime_builtin_edit'), isEmpty);
  });
  test('per-kind default: Default profile removed from PATH', () async {
    install();
    final d = await start();
    final id = (await list(d)).defaultFor('claude-code')!.profileId;
    await save(d, user('fallback'));
    await d.session.quit();
    File(
      joinPath(
        bin.path,
        Platform.isWindows ? 'claude-agent-acp.cmd' : 'claude-agent-acp',
      ),
    ).deleteSync();
    await d.restart();
    await d.waitState();
    final result = await list(d);
    final entry = result.defaultFor('claude-code')!;
    expect(entry.profileId, id);
    expect(entry.available, isFalse);
    expect(entry.reason, contains('@agentclientprotocol/claude-agent-acp'));
    expect(result.profiles.single.id, 'fallback');
  });
  test('per-kind default: Default user profile removed', () async {
    final d = await start();
    await save(d, user('a'));
    await save(d, user('b'));
    await setDefault(d, 'b');
    await restart(d);
    expect((await list(d)).defaultFor('claude-code')?.profileId, 'b');
    await remove(d, 'b');
    final result = await list(d);
    final entry = result.defaultFor('claude-code')!;
    expect(entry.profileId, 'b');
    expect(entry.available, isFalse);
    expect(entry.profileName, 'User b');
    expect(entry.reason, contains('claude-code'));
    await expectLater(setDefault(d, 'unknown'), code(ErrorCode.invalidProfile));
    await expectLater(remove(d, 'unknown'), code(ErrorCode.invalidProfile));
  });
  test('64 user profiles allowed, 65th refused and existing profile still editable', () async {
    final d = await start();
    for (var i = 0; i < 64; i++) {
      await save(d, user('u$i'));
    }
    await expectLater(
      save(d, user('overflow')),
      code(ErrorCode.invalidProfile),
    );
    await save(d, user('u0', args: ['edited']));
    expect(rows('runtime_profile'), hasLength(64));
    expect((await list(d)).profiles.first.args, ['edited']);
  });
  test(
    'removing a profile leaves every saved native record unchanged',
    () async {
      final d = await start();
      await save(d, user('u'));
      await d.session.quit();
      final db = sqlite3.open(joinPath(profile.path, 'kumiko.db'));
      db.execute(
        'INSERT INTO agent_session (id, runtime_kind, runtime_profile_id, '
        'adapter_name, adapter_version, native_session_id, role, target_host, '
        'target_path, target_identity, workspace_id, created_at, updated_at) VALUES '
        "('s', 'claude-code', 'u', 'adapter', '0.99.1', 'native', 'coding', 'local', '/target', 'identity', NULL, 'a', 'a')",
      );
      db.close();
      final before = rows('agent_session');
      await d.restart();
      await d.waitState();
      await remove(d, 'u');
      expect(rows('agent_session'), before);
    },
  );
  test('runtime mutations report store-error atomically without changing profiles or default', () async {
    final d = await start();
    await save(d, user('u'));
    final before = rows('runtime_profile');
    final defaults = rows('runtime_default');
    await d.setFault(TestFault.profileWriteFails);
    await expectLater(save(d, user('new')), code(ErrorCode.storeError));
    await expectLater(remove(d, 'u'), code(ErrorCode.storeError));
    await expectLater(setDefault(d, 'u'), code(ErrorCode.storeError));
    expect(rows('runtime_profile'), before);
    expect(rows('runtime_default'), defaults);
  });
  test('runtimes: Detection moves the executable', () async {
    final old = installNative('omp');
    final d = await start();
    final p = (await list(d)).profiles.single;
    expect(p.executable, old.path);
    await save(d, edited(p, effort: ReasoningEffort.high));
    await d.session.quit();
    old.deleteSync();
    final next = Directory(joinPath(bin.path, 'next'))..createSync();
    final replacement = installNative('omp', into: next);
    final reopened = await start(search: next);
    final detected = (await list(reopened)).profiles.single;
    expect(detected.executable, replacement.path);
    expect(detected.reasoningEffort, ReasoningEffort.high);
    expect(detected.baseArgs, ['--mode', 'rpc']);
  });

  Matcher profileLimit(String limit) => throwsA(
    isA<RpcException>()
        .having((error) => error.reason, 'reason', ErrorCode.invalidProfile)
        .having((error) => error.message, 'limit', contains(limit)),
  );

  test('runtimes: Edits too large', () async {
    installNative('omp');
    final d = await start();
    final p = (await list(d)).profiles.single;
    final saved = await save(d, edited(p, args: ['--debug']));
    await expectLater(
      save(
        d,
        edited(p, args: ['a' * maxProfileArgBytes, 'b' * maxProfileArgBytes]),
      ),
      profileLimit('8192'),
    );
    expect((await list(d)).toJson(), saved.toJson());
  });

  test('runtimes: Edits pass a count limit with the detected base', () async {
    install();
    installNative('omp');
    final d = await start();
    final before = await list(d);
    final omp = entry(before, 'builtin:omp');
    final claude = entry(before, 'builtin:claude-code');
    await expectLater(
      save(d, edited(omp, args: List.filled(maxProfileArgs - 1, ''))),
      profileLimit('$maxProfileArgs'),
    );
    await expectLater(
      save(
        d,
        edited(
          claude,
          program: 'claude',
          env: {for (var i = 0; i < maxProfileEnv; i++) 'K$i': 'v'},
        ),
      ),
      profileLimit('$maxProfileEnv'),
    );
    expect((await list(d)).toJson(), before.toJson());
    expect(rows('runtime_builtin_edit'), isEmpty);
  });

  for (final (label, action) in [
    ('Built-in not detected', 'start'),
    ('Redetected with its edits', 'redetect'),
    ('Reset while not detected', 'reset'),
  ]) {
    test('runtimes: $label', () async {
      final installed = installNative('codex');
      final d = await start();
      final p = (await list(d)).profiles.single;
      await save(d, edited(p, name: 'Codex work'), makeDefault: true);
      await d.session.quit();
      installed.deleteSync();
      await d.restart();
      await d.waitState();
      final missing = await list(d);
      expect(missing.profiles, isEmpty);
      expect(missing.defaultFor('codex')?.profileId, p.id);
      expect(missing.defaultFor('codex')?.available, isFalse);
      final retained = missing.retainedEdits.single;
      expect(
        (retained.id, retained.name, retained.reason),
        (p.id, 'Codex work', RuntimeRetainedEditReason.notDetected),
      );
      if (action == 'start') {
        final workspace = await d.openWorkspace(bin.path);
        await expectLater(
          d.connection.request(
            Method.agentStart,
            AgentStartParams(
              workspaceId: workspace.workspace.id,
              runtimeProfileId: p.id,
              runtimeKind: 'codex',
            ),
          ),
          throwsA(
            isA<RpcException>()
                .having(
                  (error) => error.reason,
                  'reason',
                  ErrorCode.noRuntimeProfile,
                )
                .having((error) => error.message, 'runtime', contains('codex')),
          ),
        );
        expect(rows('runtime_builtin_edit'), hasLength(1));
      } else if (action == 'redetect') {
        await d.session.quit();
        installNative('codex');
        await d.restart();
        await d.waitState();
        final again = await list(d);
        expect(again.profiles.single.name, 'Codex work');
        expect(again.defaultFor('codex')?.available, isTrue);
        expect(again.retainedEdits, isEmpty);
      } else {
        expect((await reset(d, p.id)).retainedEdits, isEmpty);
        expect(rows('runtime_builtin_edit'), isEmpty);
      }
    });
  }

  test(
    'runtimes: Detected path puts the edits over a limit',
    () async {
      installNative('omp');
      final d = await start();
      final p = (await list(d)).profiles.single;
      final edits = ['a' * 4080, 'b' * 4080];
      await save(d, edited(p, args: edits));
      await d.session.quit();

      // Keep every path component legal and the full Linux path under PATH_MAX.
      final deep = Directory(
        [
          bin.path,
          for (
            var bytes = utf8.encode(bin.path).length;
            bytes < 3800;
            bytes += 191
          )
            'x' * 190,
        ].join(Platform.pathSeparator),
      )..createSync(recursive: true);
      installNative('omp', into: deep);
      final reopened = await start(search: deep);
      final oversized = await list(reopened);
      expect(oversized.profiles, isEmpty);
      expect(
        oversized.retainedEdits.single.reason,
        RuntimeRetainedEditReason.overLimit,
      );
      expect(oversized.defaultFor('omp')?.available, isFalse);
      final restored = await reset(reopened, p.id);
      expect(restored.profiles.single.args, isEmpty);
      expect(restored.retainedEdits, isEmpty);

      // The edits themselves fit 8 KiB; the composed profile exceeds 12032
      // bytes while fitting in a 12288-byte protocol request.
      final detected = restored.profiles.single;
      final fixedBytes = utf8
          .encode(jsonEncode(edited(detected, args: ['', '']).toJson()))
          .length;
      final count = maxProfileBytes - 256 - fixedBytes + 1;
      final overflow = edited(
        detected,
        args: ['a' * (count ~/ 2), 'b' * (count - count ~/ 2)],
      );
      await expectLater(
        save(reopened, overflow),
        profileLimit('${maxProfileBytes - 256}'),
      );
      expect(rows('runtime_builtin_edit'), isEmpty);
    },
    skip: !Platform.isLinux
        ? 'A 4 KiB executable path requires Linux PATH_MAX'
        : false,
  );

  test('runtimes: Copy keeps an edited Command', () async {
    final old = installNative('omp');
    final d = await start();
    final p = (await list(d)).profiles.single;
    final path = '${old.path}.replacement';
    final built = (await save(
      d,
      edited(p, executable: path, args: ['--debug']),
    )).profiles.single;
    final copy = user(
      'copy',
      kind: 'omp',
      executable: built.executable,
      args: [...built.baseArgs!, ...built.args],
      env: built.env,
    );
    await save(d, copy);
    final restored = await reset(d, p.id);
    expect(entry(restored, p.id).executable, old.path);
    expect(entry(restored, 'copy').toJson(), copy.toJson());
    expect(entry(restored, 'copy').executable, path);
  });

  test('runtimes: Copy of a built-in with the longest name', () async {
    installNative('omp');
    final d = await start();
    final p = (await list(d)).profiles.single;
    final built = (await save(
      d,
      edited(p, name: '${'x' * 250}🙂xy'),
    )).profiles.single;
    final copy = RuntimeProfile(
      id: 'copy',
      name: '${'x' * 250} copy',
      runtimeKind: built.runtimeKind,
      executable: built.executable,
      args: [...built.baseArgs!, ...built.args],
      env: built.env,
    );
    expect(entry(await save(d, copy), 'copy').toJson(), copy.toJson());
  });

  test('runtimes: Unknown level refused', () async {
    final d = await start();
    final before = await setLevel(d, PermissionLevel.ask);
    await expectLater(
      d.connection.request(Method.runtimeSetLevel, {'level': 'trusted'}),
      throwsA(
        isA<RpcException>()
            .having((e) => e.reason, 'reason', ErrorCode.invalidParams)
            .having((e) => e.message, 'value', contains('trusted')),
      ),
    );
    expect((await list(d)).toJson(), before.toJson());
  });

  test('protocol: Save answers with the list', () async {
    final d = await start();
    await save(d, user('before'));
    final before = await list(d);
    final p = edited(user('claude-long'), effort: ReasoningEffort.high);
    final after = await save(d, p, makeDefault: true);
    expect(after.generation, greaterThan(before.generation));
    expect(entry(after, p.id).toJson(), p.toJson());
    expect(after.defaultFor(p.runtimeKind)?.profileId, p.id);
    expect((await list(d)).toJson(), after.toJson());
  });

  test('protocol: List cannot be built after the change', () async {
    final d = await start();
    final before = await save(d, user('kept'));
    final defaults = rows('runtime_default');
    await d.connection.request(Method.testFaultSet, {
      'fault': 'runtimeListTooLarge',
      'enabled': true,
    });
    try {
      await expectLater(
        save(d, user('oversize'), makeDefault: true),
        code(ErrorCode.listTooLarge),
      );
    } finally {
      await d.connection.request(Method.testFaultSet, {
        'fault': 'runtimeListTooLarge',
        'enabled': false,
      });
    }
    expect(rows('runtime_default'), defaults);
    expect(rows('runtime_profile').single['id'], 'kept');
    expect((await list(d)).toJson(), before.toJson());
  });

  test('protocol: Retried save keeps the profile identity', () async {
    final d = await start();
    final p = user('kept');
    await save(d, p, makeDefault: true);
    await restart(d);
    final after = await save(
      d,
      edited(p, name: 'Updated', model: 'opus'),
      makeDefault: true,
    );
    expect(after.profiles.single.id, p.id);
    expect(after.profiles.single.name, 'Updated');
    expect(after.profiles.single.model, 'opus');
    expect(rows('runtime_profile'), hasLength(1));
  });

  test('runtimes: Save refused', () async {
    final d = await start();
    await expectLater(
      save(
        d,
        user(
          'blocked',
          kind: 'omp',
          args: ['--mode', 'rpc', '--thinking=high'],
        ),
      ),
      throwsA(
        isA<RpcException>()
            .having(
              (e) => e.reason,
              'reason',
              ErrorCode.runtimeArgumentConflict,
            )
            .having((e) => e.data, 'argument', {
              'flag': '--thinking',
              'field': 'reasoningEffort',
            }),
      ),
    );
    expect(rows('runtime_profile'), isEmpty);
  });

  test('protocol: Refused change', () async {
    final d = await start();
    final before = await save(d, user('kept', kind: 'omp'));
    final stored = rows('runtime_profile');
    await expectLater(
      save(
        d,
        user(
          'blocked',
          kind: 'omp',
          args: ['--mode', 'rpc', '--thinking=high'],
        ),
      ),
      throwsA(
        isA<RpcException>()
            .having(
              (e) => e.reason,
              'reason',
              ErrorCode.runtimeArgumentConflict,
            )
            .having((e) => e.data, 'argument', {
              'flag': '--thinking',
              'field': 'reasoningEffort',
            }),
      ),
    );
    expect((await list(d)).toJson(), before.toJson());
    expect(rows('runtime_profile'), stored);
  });

  test('protocol: Inherited level changes the fingerprint', () async {
    installNative('omp');
    final d = await start();
    final custom = edited(
      user('p', kind: 'omp', args: ['--mode', 'rpc']),
      permissions: PermissionLevel.ask,
    );
    final before = await save(d, custom);
    final inherited = before.statuses['builtin:omp']!;
    final overridden = before.statuses['p']!;
    expect(
      (inherited.settings as RuntimeSettingsApplied).level,
      PermissionLevel.fullAccess,
    );
    expect(
      (overridden.settings as RuntimeSettingsApplied).level,
      PermissionLevel.ask,
    );
    final after = await setLevel(d, PermissionLevel.ask);
    expect(
      after.statuses['builtin:omp']?.fingerprint,
      isNot(inherited.fingerprint),
    );
    expect(after.statuses['p']?.fingerprint, overridden.fingerprint);
  });

  test('protocol: Same native mode keeps the fingerprint', () async {
    installNative('omp');
    final d = await start();
    final before = await setLevel(d, PermissionLevel.acceptEdits);
    final after = await setLevel(d, PermissionLevel.approveForMe);
    final status = after.statuses['builtin:omp']!;
    expect(status.fingerprint, before.statuses['builtin:omp']!.fingerprint);
    final settings = status.settings as RuntimeSettingsApplied;
    expect(settings.level, PermissionLevel.acceptEdits);
    expect(settings.inPlaceOf, PermissionLevel.approveForMe);
    expect(settings.nativeMode, 'write');
  });

  test('protocol: Codex fingerprint ignores the level', () async {
    installNative('codex');
    final d = await start();
    final before = await list(d);
    final after = await setLevel(d, PermissionLevel.ask);
    final status = after.statuses['builtin:codex']!;
    expect(status.settings.toJson(), {
      'applied': false,
      'reason': 'agent-config',
    });
    expect(status.fingerprint, before.statuses['builtin:codex']!.fingerprint);
  });

  Future<AgentPeer> startUnqualifiedFixture(Desktop d, String workspace) async {
    final peer = AgentPeer(d);
    peer.started = AgentStartResult.fromJson(
      await peer.call(
        Method.agentStart,
        AgentStartParams(
          workspaceId: workspace,
          runtimeProfileId: 'acp',
          startAnyway: true,
        ).toJson(),
      ),
    );
    return peer;
  }

  test('protocol: Model report raises the generation', () async {
    final d = await start();
    final work = await d.openWorkspace(bin.path);
    await saveAgentFixture(
      d,
      bin,
      script: {
        'newConfigOptions': [
          fixtureConfigOption('mode', claudeFixtureModes),
          {
            'id': 'model',
            'name': 'Model',
            'category': 'model',
            'type': 'select',
            'currentValue': 'opus',
            'options': [
              {'value': 'opus', 'name': 'Opus'},
              {'value': 'sonnet', 'name': 'Sonnet'},
            ],
          },
        ],
      },
    );
    final before = await list(d);
    final peer = AgentPeer(d);
    await peer.start(work.workspace.id);
    await peer.attach();
    await peer.wait(
      Method.agentState,
      where: (params) => params['state'] == 'idle',
    );
    final after = await list(d);
    expect(before.models, isEmpty);
    expect(after.models['claude-code'], ['opus', 'sonnet']);
    expect(after.generation, greaterThan(before.generation));
    expect((await list(d)).generation, after.generation);
    await peer.close();
  });

  test(
    'protocol: Start anyway fingerprints the launch without settings',
    () async {
      final d = await start();
      final work = await d.openWorkspace(bin.path);
      await saveAgentFixture(
        d,
        bin,
        script: {
          'agentInfo': {
            'name': 'scripted-acp',
            'version': 'unqualified-for-settings',
          },
        },
      );
      final before = await list(d);

      Future<AgentRunSettings> run() async {
        final peer = await startUnqualifiedFixture(d, work.workspace.id);
        final received = Completer<void>();
        var expectedCount = -1;
        await peer.attach(
          onEvent: (_) {
            if (peer.events.length == expectedCount) received.complete();
          },
        );
        await peer.wait(
          Method.agentState,
          where: (params) => params['state'] == 'idle',
        );
        await peer.close();
        final exit = AgentExitedParams.fromJson(
          peer.of(Method.agentExited).single,
        );
        expectedCount = exit.eventCount;
        if (peer.events.length < expectedCount) await received.future;
        return AgentEvent.fromJson(
          peer.events.singleWhere((event) => event['kind'] == 'settings'),
        ).settings!;
      }

      final first = await run();
      expect(
        (first.settings as RuntimeSettingsNotApplied).reason,
        'adapter-unqualified',
      );
      expect(first.fingerprint, isNot(before.statuses['acp']!.fingerprint));
      final after = await setLevel(d, PermissionLevel.ask);
      expect(
        after.statuses['acp']!.fingerprint,
        isNot(before.statuses['acp']!.fingerprint),
      );
      expect((await run()).fingerprint, first.fingerprint);
    },
  );

  void seedRuntimeRows(List<RuntimeProfile> profiles) {
    final db = sqlite3.open(joinPath(profile.path, 'kumiko.db'));
    try {
      for (final p in profiles) {
        db.execute(
          'INSERT INTO runtime_profile('
          'id, name, runtime_kind, executable, args_json, env_json, created_at, updated_at'
          ") VALUES (?, ?, ?, ?, ?, ?, 'same', 'same')",
          [
            p.id,
            p.name,
            p.runtimeKind,
            p.executable,
            jsonEncode(p.args),
            jsonEncode(p.env),
          ],
        );
      }
    } finally {
      db.close();
    }
  }

  test('runtimes: Limit reached', () async {
    install();
    final d = await start();
    await d.session.quit();
    seedRuntimeRows([for (var i = 0; i < 64; i++) user('m$i')]);
    await d.restart();
    await d.waitState();
    final before = await list(d);
    final p = entry(before, 'builtin:claude-code');
    final saved = await save(d, edited(p, model: 'opus'));
    expect(entry(saved, p.id).model, 'opus');
    expect(saved.profiles, hasLength(65));
    await expectLater(
      save(d, user('overflow')),
      code(ErrorCode.invalidProfile),
    );
    expect(rows('runtime_profile'), hasLength(64));
    expect(rows('runtime_builtin_edit'), hasLength(1));
  });

  for (final (label, args, flag, count, convertible) in [
    (
      'protocol: One flag repeated with different values',
      ['--approval-mode=never', '--approval-mode=always-ask'],
      '--approval-mode',
      2,
      false,
    ),
    (
      'runtimes: Inline value before a positional argument',
      ['--thinking=high', 'notes.md'],
      '--thinking',
      1,
      true,
    ),
  ]) {
    test(label, () async {
      final d = await start();
      await d.session.quit();
      seedRuntimeRows([user('legacy', kind: 'omp', args: args)]);
      await d.restart();
      await d.waitState();
      final result = await list(d);
      expect(result.profiles.single.args, args);
      final report = result.statuses['legacy']!.managedArguments.single;
      expect(
        (report.flag, report.count, report.convertible),
        (flag, count, convertible),
      );
    });
  }

  test(
    'per-kind default: Each detected runtime gets its own default',
    () async {
      install();
      installNative('codex');
      installNative('omp');
      final d = await start();
      final result = await list(d);
      expect(
        result.defaults.map((entry) => entry.profileId),
        supportedRuntimeKinds.map((kind) => 'builtin:$kind'),
      );
      expect(result.defaults.every((entry) => entry.available), isTrue);
      expect(
        rows('runtime_default').map((row) => row['runtime_kind']),
        supportedRuntimeKinds,
      );
    },
  );

  test(
    'per-kind default: Setting a Codex default leaves Claude Code\'s',
    () async {
      final d = await start();
      await save(d, user('claude'));
      await save(d, user('first', kind: 'codex'));
      await save(d, user('second', kind: 'codex'));
      await setDefault(d, 'second', 'codex');
      final result = await list(d);
      expect(result.defaultFor('claude-code')?.profileId, 'claude');
      expect(result.defaultFor('codex')?.profileId, 'second');
    },
  );

  test(
    'per-kind default: Later detection does not replace a default',
    () async {
      final d = await start();
      await save(d, user('custom', kind: 'codex'));
      installNative('codex');
      await restart(d);
      final result = await list(d);
      expect(
        result.profiles.map((profile) => profile.id),
        contains('builtin:codex'),
      );
      expect(result.defaultFor('codex')?.profileId, 'custom');
    },
  );

  test(
    'per-kind default: Codex added beside existing Claude default',
    () async {
      final d = await start();
      await save(d, user('claude'));
      installNative('codex');
      await restart(d);
      final result = await list(d);
      expect(result.defaultFor('claude-code')?.profileId, 'claude');
      expect(result.defaultFor('codex')?.profileId, 'builtin:codex');
    },
  );

  test('per-kind default: OMP is the only detected runtime', () async {
    installNative('omp');
    final result = await list(await start());
    expect(result.profiles.single.id, 'builtin:omp');
    expect(result.defaultFor('omp')?.profileId, 'builtin:omp');
    expect(result.defaultFor('claude-code')?.profileId, isNull);
    expect(result.defaultFor('codex')?.profileId, isNull);
  });

  test('per-kind default: Default id reused by another kind', () async {
    final d = await start();
    await save(d, user('shared', kind: 'codex'));
    await remove(d, 'shared');
    await save(d, user('shared', kind: 'omp'));
    final result = await list(d);
    expect(result.defaultFor('codex')?.profileId, 'shared');
    expect(result.defaultFor('codex')?.available, isFalse);
    expect(result.defaultFor('omp')?.profileId, 'shared');
    expect(result.defaultFor('omp')?.available, isTrue);
  });

  test('per-kind default: Missing default shows its last name', () async {
    final d = await start();
    await save(d, user('stable-id', kind: 'codex'));
    await save(
      d,
      const RuntimeProfile(
        id: 'stable-id',
        name: 'Renamed profile',
        runtimeKind: 'codex',
        executable: 'node',
      ),
    );
    await remove(d, 'stable-id');
    await restart(d);
    final entry = (await list(d)).defaultFor('codex')!;
    expect(entry.profileId, 'stable-id');
    expect(entry.profileName, 'Renamed profile');
    expect(entry.available, isFalse);
  });

  test(
    'per-kind default: Default of a kind whose only profile was removed',
    () async {
      final d = await start();
      await save(d, user('only', kind: 'omp'));
      await remove(d, 'only');
      final result = await list(d);
      expect(result.profiles, isEmpty);
      expect(result.defaultFor('omp')?.profileId, 'only');
      expect(result.defaultFor('omp')?.available, isFalse);
    },
  );

  test('per-kind default: Setting a default for an unknown profile', () async {
    final d = await start();
    await save(d, user('current', kind: 'codex'));
    final before = rows('runtime_default');
    await expectLater(
      setDefault(d, 'unknown', 'codex'),
      code(ErrorCode.invalidProfile),
    );
    expect(rows('runtime_default'), before);
  });

  for (final hasDefault in [false, true]) {
    test(
      'per-kind default: Unsupported runtime kind is not reconciled (stored: $hasDefault)',
      () async {
        final d = await start();
        await d.session.quit();
        seedRuntimeRows([user('legacy', kind: 'future')]);
        if (hasDefault) {
          final db = sqlite3.open(joinPath(profile.path, 'kumiko.db'));
          try {
            db.execute(
              "INSERT INTO runtime_default VALUES ('future', 'legacy', 'Legacy')",
            );
          } finally {
            db.close();
          }
        }
        Iterable<Map<String, Object?>> futureDefaults() =>
            rows('runtime_default')
                .where((row) => row['runtime_kind'] == 'future');
        final before = futureDefaults().toList();
        await d.restart();
        await d.waitState();
        final result = await list(d);
        expect(result.profiles.single.id, 'legacy');
        expect(result.defaultFor('future'), isNull);
        expect(futureDefaults(), before);
        final afterSave = await save(d, user('new', kind: 'codex'));
        expect(afterSave.defaultFor('codex')?.profileId, 'new');
        expect(futureDefaults(), before);
      },
    );
  }

  test('automatic default: First Codex profile saved', () async {
    final d = await start();
    await save(d, user('custom', kind: 'codex'));
    expect(rows('runtime_default').single['profile_id'], 'custom');
  });

  test(
    'automatic default: Saving after the only default was removed',
    () async {
      final d = await start();
      await save(d, user('past'));
      await remove(d, 'past');
      await save(d, user('new'));
      final entry = (await list(d)).defaultFor('claude-code')!;
      expect(entry.profileId, 'past');
      expect(entry.available, isFalse);
    },
  );

  for (final edit in [false, true]) {
    test(
      edit
          ? 'automatic default: Editing a later profile before the first list'
          : 'automatic default: Several user profiles, no built-in',
      () async {
        final d = await start();
        await d.session.quit();
        seedRuntimeRows([
          user('z-first', kind: 'codex'),
          user('a-second', kind: 'codex'),
        ]);
        await d.restart();
        await d.waitState();
        if (edit) {
          await save(d, user('a-second', kind: 'codex', args: ['edited']));
        }
        expect((await list(d)).defaultFor('codex')?.profileId, 'z-first');
      },
    );
  }

  test('automatic default: Kind with no profile', () async {
    final d = await start();
    await save(d, user('only'));
    final entry = (await list(d)).defaultFor('omp')!;
    expect(entry.profileId, isNull);
    expect(entry.reason, contains('Install the native OMP CLI'));
    expect(rows('runtime_default').map((row) => row['runtime_kind']), [
      'claude-code',
    ]);
  });

  test('automatic default: Store write fails while choosing', () async {
    install();
    final d = await start();
    await d.setFault(TestFault.profileWriteFails);
    await expectLater(list(d), code(ErrorCode.storeError));
    expect(rows('runtime_default'), isEmpty);
    await restart(d);
    expect((await list(d)).defaultFor('claude-code')?.available, isTrue);
  });

  test(
    'profile kind: Changing the kind of an existing profile is refused',
    () async {
      final d = await start();
      await save(d, user('same'));
      final before = rows('runtime_default');
      await expectLater(
        save(d, user('same', kind: 'codex')),
        code(ErrorCode.invalidProfile),
      );
      expect((await list(d)).profiles.single.runtimeKind, 'claude-code');
      expect(rows('runtime_default'), before);
    },
  );

  test('profile kind: Unsupported kind refused', () async {
    final d = await start();
    await expectLater(
      save(d, user('new', kind: 'future')),
      code(ErrorCode.invalidProfile),
    );
    expect(rows('runtime_profile'), isEmpty);
    expect(rows('runtime_default'), isEmpty);
  });

  test(
    'setDefault kind: Id reused by another kind while the picker is open',
    () async {
      final d = await start();
      await save(d, user('pick', kind: 'codex'));
      await remove(d, 'pick');
      await save(d, user('omp-default', kind: 'omp'));
      await save(d, user('pick', kind: 'omp'));
      final before = rows('runtime_default');
      await expectLater(
        setDefault(d, 'pick', 'codex'),
        code(ErrorCode.invalidProfile),
      );
      expect(rows('runtime_default'), before);
    },
  );

  test('setDefault kind: Default set for its own kind', () async {
    final d = await start();
    await save(d, user('initial', kind: 'omp'));
    await save(d, user('chosen', kind: 'omp'));
    await setDefault(d, 'chosen', 'omp');
    expect((await list(d)).defaultFor('omp')?.profileId, 'chosen');
  });

  test('runtime methods require negotiated agent capability while shell profiles still work', () async {
    final d = await start(agent: false);
    await expectLater(list(d), code(ErrorCode.methodNotAvailable));
    expect((await d.listProfiles()).profiles, isA<List<ShellProfile>>());
    await expectLater(save(d, user('u')), code(ErrorCode.methodNotAvailable));
    await expectLater(remove(d, 'u'), code(ErrorCode.methodNotAvailable));
    await expectLater(setDefault(d, 'u'), code(ErrorCode.methodNotAvailable));
  });
}
