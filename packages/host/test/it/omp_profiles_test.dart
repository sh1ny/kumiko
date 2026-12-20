import 'dart:convert';
import 'dart:io';

import 'package:host_protocol/host_protocol.dart';
import 'package:path/path.dart' as p;
import 'package:process_containment/process_containment.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'support/harness.dart';
import 'support/omp_support.dart'
    show OmpFixture, AgentPeer, agentRows, ompCaps, rpcCode;
import 'support/terminal_support.dart';

void main() {
  setUpAll(buildTestHost);
  late Directory profile;
  late Directory bin;
  setUp(() {
    profile = tempDir('omp_profiles');
    bin = tempDir('omp_bin');
    addTearDown(() => deleteTree(profile));
    addTearDown(() => deleteTree(bin));
  });

  String executable(String dir, String name) {
    final file = File(p.join(dir, Platform.isWindows ? '$name.exe' : name))
      ..createSync(recursive: true);
    if (!Platform.isWindows) chmodPath(file.path, 0x1c0);
    return file.path;
  }

  Future<Desktop> start() async {
    final desktop = await Desktop.start(
      profile,
      capabilities: {...testCapabilities, Capability.agent, Capability.omp},
      environment: {
        'KUMIKO_TEST_RUNTIME_PATH': bin.path,
        'KUMIKO_TEST_SHELL_PATH': '',
        'LOCALAPPDATA': bin.path,
      },
    );
    addTearDown(desktop.dispose);
    await desktop.waitState();
    return desktop;
  }

  Future<RuntimeListResult> list(Desktop desktop) async =>
      RuntimeListResult.fromJson(
        await desktop.connection.request(
          Method.runtimeList,
          const EmptyParams(),
        ) as Json,
      );

  test('OMP: OMP is the only detected runtime', () async {
    final omp = executable(bin.path, 'omp');
    final desktop = await start();
    final first = await list(desktop);
    final builtin = first.profiles.single;
    expect(builtin.id, 'builtin:omp');
    expect(builtin.isBuiltin, isTrue);
    expect(builtin.runtimeKind, 'omp');
    expect(builtin.executable, omp);
    expect(builtin.baseArgs, ['--mode', 'rpc']);
    expect(builtin.args, isEmpty);
    expect(first.defaultFor('omp')?.profileId, builtin.id);
    expect(first.defaultFor('omp')?.available, isTrue);

    executable(bin.path, 'codex');
    await desktop.session.quit();
    await desktop.restart();
    await desktop.waitState();
    final next = await list(desktop);
    expect(next.profiles.map((profile) => profile.runtimeKind), [
      'codex',
      'omp',
    ]);
    expect(next.defaultFor('omp')?.profileId, builtin.id);
    expect(LedgerView(profile).units(), isEmpty);
  });

  test('OMP: detected built-in can be selected as the default', () async {
    executable(bin.path, 'codex');
    executable(bin.path, 'omp');
    final desktop = await start();
    expect(
      (await list(desktop)).defaultFor('codex')?.profileId,
      'builtin:codex',
    );

    await desktop.connection.request(
      Method.runtimeSetDefault,
      const RuntimeSetDefaultParams('builtin:omp', 'omp'),
    );
    await desktop.session.quit();
    await desktop.restart();
    await desktop.waitState();
    final current = await list(desktop);
    expect(current.defaultFor('omp')?.profileId, 'builtin:omp');
    expect(current.defaultFor('omp')?.available, isTrue);
    expect(current.defaultFor('codex')?.profileId, 'builtin:codex');
  });

  test('OMP: Only a shim exists', () async {
    File(p.join(bin.path, 'omp.cmd')).createSync();
    File(p.join(bin.path, 'omp.ps1')).createSync();
    final result = await list(await start());
    expect(result.profiles, isEmpty);
    expect(
      result.defaultFor('omp')?.reason,
      contains('Install the native OMP CLI'),
    );
    expect(LedgerView(profile).units(), isEmpty);
  });

  test('OMP: Only a private copy exists', () async {
    final private = Directory(p.join(bin.path, 'Tern', 'private'));
    final copy = copyTestHostBundle(
      private,
      executableName: Platform.isWindows ? 'omp.exe' : 'omp',
    );
    final fixture = OmpFixture(profile, bin);
    await fixture.open(
      environment: {'KUMIKO_TEST_RUNTIME_PATH': bin.path},
      executable: copy.path,
    );
    final result = await list(fixture.desktop);
    expect(result.profiles.map((profile) => profile.id), ['scripted-omp']);
    final peer = await fixture.start();
    expect(peer.started.adapter.name, 'omp-rpc');
    await peer.close();
    expect(LedgerView(profile).units(), isEmpty);
  });

  List<Json> rootLaunches(OmpFixture fixture) =>
      fixture.reports.where((report) => report['launch'] == 'root').toList();

  test('OMP: OMP argv profile', () async {
    final fixture = OmpFixture(profile, bin);
    await fixture.open(
      profileArgs: ['--mode', 'rpc'],
      permissions: PermissionLevel.acceptEdits,
    );
    final peer = await fixture.start();
    expect((rootLaunches(fixture).single['argv']! as List).take(3), [
      '--approval-mode=write',
      '--mode',
      'rpc',
    ]);
    await peer.close();
  });

  test('runtimes: Settings first', () async {
    final fixture = OmpFixture(profile, bin);
    await fixture.open(
      profileArgs: ['--mode', 'rpc'],
      effort: ReasoningEffort.high,
      permissions: PermissionLevel.fullAccess,
    );
    final peer = await fixture.start();
    expect((rootLaunches(fixture).single['argv']! as List).take(4), [
      '--approval-mode=yolo',
      '--thinking=high',
      '--mode',
      'rpc',
    ]);
    await peer.close();
  });

  test('runtimes: Profile arguments cannot take the settings', () async {
    final fixture = OmpFixture(profile, bin);
    await fixture.open(
      profileArgs: ['--mode', 'rpc', '--append-system-prompt'],
      permissions: PermissionLevel.ask,
    );
    final peer = await fixture.start();
    expect((rootLaunches(fixture).single['argv']! as List).take(4), [
      '--approval-mode=always-ask',
      '--mode',
      'rpc',
      '--append-system-prompt',
    ]);
    await peer.close();
  });

  test('runtimes: Profile overrides the level', () async {
    final fixture = OmpFixture(profile, bin);
    copyTestHostBundle(
      bin,
      executableName: Platform.isWindows ? 'omp.exe' : 'omp',
    );
    // Put the copied bundle's bin directory on the test-only search path.
    await fixture.open(
      permissions: PermissionLevel.ask,
      environment: {
        'KUMIKO_TEST_RUNTIME_PATH': p.join(bin.path, 'bin'),
        'KUMIKO_TEST_OMP_ROOT_SCRIPT': p.join(profile.path, 'omp-script.json'),
      },
    );
    final custom = await fixture.start();
    final native = AgentPeer(fixture.desktop)
      ..started = AgentStartResult.fromJson(
        (await fixture.desktop.connection.request(
          Method.agentStart,
          AgentStartParams(
            workspaceId: fixture.workspace,
            runtimeProfileId: 'builtin:omp',
            runtimeKind: 'omp',
          ),
        )) as Json,
      );
    await native.attach();
    expect(rootLaunches(fixture).map((r) => (r['argv']! as List).first), [
      '--approval-mode=always-ask',
      '--approval-mode=yolo',
    ]);
    await custom.close();
    await native.close();
  });

  test('runtimes: OMP asked to approve for the user', () async {
    final fixture = OmpFixture(profile, bin);
    await fixture.open(permissions: PermissionLevel.approveForMe);
    final settings =
        (await list(fixture.desktop)).statuses['scripted-omp']!.settings
            as RuntimeSettingsApplied;
    expect(settings.level, PermissionLevel.acceptEdits);
    expect(settings.inPlaceOf, PermissionLevel.approveForMe);
    final peer = await fixture.start();
    expect(
      (rootLaunches(fixture).single['argv']! as List).first,
      '--approval-mode=write',
    );
    await peer.close();
  });

  test('runtimes: Stored profile flagged and refused at start', () async {
    final fixture = OmpFixture(profile, bin);
    await fixture.open();
    final desktop = fixture.desktop;
    await desktop.session.quit();
    final changedArgs = [...fixture.argv, '--approval-mode', 'yolo'];
    final db = sqlite3.open(p.join(profile.path, 'kumiko.db'));
    try {
      db.execute('UPDATE runtime_profile SET args_json = ?', [
        jsonEncode(changedArgs),
      ]);
    } finally {
      db.close();
    }
    await desktop.restart();
    await desktop.waitState();
    await desktop.checkWorkspace(fixture.workspace);
    final listed = await list(desktop);
    final match = listed.statuses['scripted-omp']!.managedArguments.single;
    expect(match.flag, '--approval-mode');
    expect(match.field, ManagedProfileField.permissions);
    expect(listed.profiles.single.args, changedArgs);
    await expectLater(
      fixture.start(),
      rpcCode(ErrorCode.runtimeArgumentConflict),
    );
    expect(fixture.reports, isEmpty);
    expect(agentRows(profile), isEmpty);
    expect((await list(desktop)).toJson(), listed.toJson());
  });

  test('runtimes: OMP older than the settings minimum', () async {
    final fixture = OmpFixture(
      profile,
      bin,
      script: {'versionOutput': 'omp/19.8.3'},
    );
    await fixture.open();
    await expectLater(
      fixture.desktop.connection.request(
        Method.agentStart,
        AgentStartParams(
          workspaceId: fixture.workspace,
          runtimeProfileId: 'scripted-omp',
          startAnyway: true,
        ),
      ),
      throwsA(
        isA<RpcException>()
            .having(
              (e) => e.reason,
              'reason',
              ErrorCode.settingsVersionUnsupported,
            )
            .having(
              (e) => e.message,
              'message',
              allOf(contains('19.8.3'), contains('19.8.4')),
            ),
      ),
    );
    expect(fixture.reports.map((r) => r['launch']), ['probe']);
    expect(agentRows(profile), isEmpty);
  });

  test('runtimes: Continue with a start-only argument', () async {
    final sessionFile = File(p.join(profile.path, 'native.jsonl'))
      ..writeAsStringSync(
        '${jsonEncode({'type': 'session', 'id': 'native', 'cwd': bin.path})}\n',
      );
    final fixture = OmpFixture(
      profile,
      bin,
      script: {
        'commands': {
          'get_state': [
            [
              {
                'type': 'response',
                'id': r'$id',
                'success': true,
                'data': {
                  'sessionId': 'native',
                  'sessionFile': sessionFile.path,
                },
              },
            ],
          ],
        },
      },
    );
    await fixture.open(
      caps: {...ompCaps, Capability.ompHistory},
      profileArgs: ['--mode', 'rpc', '--append-system-prompt'],
    );
    final peer = await fixture.start();
    await peer.close();
    final before = agentRows(profile);
    await expectLater(
      peer.call(Method.agentContinue),
      throwsA(
        isA<RpcException>()
            .having((e) => e.reason, 'reason', ErrorCode.noRuntimeProfile)
            .having(
              (e) => e.message,
              'argument',
              contains('--append-system-prompt'),
            ),
      ),
    );
    expect(fixture.reports.map((r) => r['launch']).whereType<String>(), [
      'probe',
      'root',
    ]);
    expect(agentRows(profile), before);
  });

  test('OMP: Profile override does not leak', () async {
    final fixture = OmpFixture(profile, bin);
    await fixture.open(
      profileEnvironment: {'OMP_PROFILE_CANARY': 'first-profile-only'},
    );
    await fixture.start();
    await fixture.desktop.connection.request(
      Method.runtimeSave,
      RuntimeSaveParams(
        RuntimeProfile(
          id: 'second-omp',
          name: 'Second OMP',
          runtimeKind: 'omp',
          executable: testHostExecutable(),
          args: fixture.argv,
        ),
      ),
    );
    await fixture.desktop.connection.request(
      Method.agentStart,
      AgentStartParams(
        workspaceId: fixture.workspace,
        runtimeProfileId: 'second-omp',
      ),
    );
    final reports = fixture.reports.where((r) => r['launch'] == 'root');
    expect(reports.map((r) => r['profileCanary']), [
      'first-profile-only',
      null,
    ]);
    const key = 'OMP_PROFILE_CANARY';
    final desktop = fixture.desktop;
    await desktop.saveFixtureProfile(cwd: bin.path);
    final terminal = await desktop.openTerminal('fixture');
    await terminal.waitForText('READY;');
    await terminal.send('env $key');
    final response = RegExp('ENV:$key=([^;]*);');
    await eventually(() => response.hasMatch(terminal.text));
    final value = response.firstMatch(terminal.text)!.group(1)!;
    expect(utf8.decode(base64.decode(value)), '-');
    await terminal.close();
    await terminal.waitExited();
  });
}
