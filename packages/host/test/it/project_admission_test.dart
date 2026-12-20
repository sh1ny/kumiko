@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:host_protocol/host_protocol.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'support/agent_support.dart';
import 'support/harness.dart';
import 'support/terminal_support.dart';

void main() {
  setUpAll(buildTestHost);
  late Desktop desktop;
  late Directory root;
  late WorkspaceRecord checkout;
  late WorkspaceRecord folder;
  late File report;
  late AgentPeer agent;

  setUp(() async {
    final temp = tempDir('project_admission_');
    addTearDown(() => deleteTree(temp));
    final profile = Directory(p.join(temp.path, 'profile'))..createSync();
    root = Directory(p.join(temp.path, 'checkout'))..createSync();
    final child = Directory(p.join(root.path, 'packages', 'host'))
      ..createSync(recursive: true);
    final init = await Process.run(
      'git',
      ['init', '--quiet', '--initial-branch=main'],
      workingDirectory: root.path,
      includeParentEnvironment: false,
      environment: {
        for (final entry in Platform.environment.entries)
          if (!entry.key.toUpperCase().startsWith('GIT_'))
            entry.key: entry.value,
      },
    );
    expect(init.exitCode, 0, reason: '${init.stderr}');
    desktop = await Desktop.start(
      profile,
      capabilities: {...testCapabilities, Capability.agent},
      environment: {
        'KUMIKO_TEST_RUNTIME_PATH': '',
        'KUMIKO_TEST_SHELL_PATH': '',
        'KUMIKO_TEST_RESOLVE_TIMEOUT_MS': '180000',
        'KUMIKO_TEST_QUALIFIED_ADAPTERS':
            '[["scripted-acp","test-only",["load","resume","settings"]]]',
      },
    );
    addTearDown(desktop.dispose);
    await desktop.waitState();
    checkout = (await desktop.openWorkspace(root.path)).workspace;
    folder = (await desktop.openWorkspace(child.path)).workspace;
    expect(FileSystemEntity.identicalSync(folder.path, child.path), isTrue);
    await desktop.saveFixtureProfile();
    await desktop.saveFixtureProfile(id: 'override', cwd: checkout.path);
    report = await saveAgentFixture(
      desktop,
      child,
      script: {
        'reportLaunch': true,
        'agentCapabilities': {'loadSession': true},
      },
    );
    agent = AgentPeer(desktop);
    await agent.start(folder.id, runtime: 'acp');
    await agent.attach();
    await agent.close();
    await agent.call(Method.agentRelease);
  });

  Future<void> waitHeld(String path) => eventually(
    () async {
      final stats =
          await desktop.connection.request('test/agent.stats', {}) as Json;
      return (stats['heldResolutions'] as Json)[path] == 1;
    },
    within: const Duration(minutes: 2),
    reason: 'no resolver reached the barrier for $path',
  );

  Future<OpenTerminal> shell(String profile) async {
    final terminal = await desktop.openTerminal(
      profile,
      workspaceId: folder.id,
    );
    await terminal.waitForText('READY;', within: const Duration(minutes: 2));
    return terminal;
  }

  Future<void> echo(OpenTerminal terminal, String text) async {
    await terminal.send('echo $text');
    await terminal.waitForText(
      'ECHO:$text;',
      within: const Duration(minutes: 2),
    );
  }

  Future<Object?> launch(String method) => switch (method) {
    Method.terminalOpen => desktop.openTerminalRaw(
      'override',
      workspaceId: folder.id,
    ),
    Method.agentStart => agent.call(method, {
      'workspaceId': folder.id,
      'runtimeProfileId': 'acp',
    }),
    Method.agentContinue => agent.call(method),
    _ => throw ArgumentError(method),
  };
  const launches = [
    Method.terminalOpen,
    Method.agentStart,
    Method.agentContinue,
  ];
  Matcher refused(String method) => rpcCode(
    method == Method.agentContinue
        ? ErrorCode.resumeUnavailable
        : ErrorCode.workspaceUnavailable,
  );

  int launchesSoFar() =>
      readHostLog(desktop.profile)
          .where((event) => event['op'] == 'unit-launched')
          .length;

  test('E9 Git fails with a shell running', () async {
    final live = await shell('fixture');
    final saved = agentRows(desktop.profile);
    final running = LedgerView(desktop.profile).units();
    final head = File(p.join(root.path, '.git', 'HEAD'));
    final original = head.readAsBytesSync();
    head.writeAsStringSync('invalid HEAD\n');
    await desktop.resolveFault(folder.path, hang: true);
    final check = desktop.checkWorkspace(folder.id);
    try {
      await waitHeld(folder.path);
      await echo(live, 'checking');
      final before = launchesSoFar();
      for (final method in launches) {
        await expectLater(
          launch(method),
          refused(method),
          reason: 'checking: $method',
        );
      }
      expect(launchesSoFar(), before, reason: 'no spawn during a check');
    } finally {
      await desktop.releaseResolve(folder.path);
      await check;
    }
    final failed = (await check).workspace;
    expect(failed.availability, Availability.unavailable);
    expect(failed.reason, isNotEmpty);
    await echo(live, 'failed');
    final before = launchesSoFar();
    for (final method in launches) {
      await expectLater(
        launch(method),
        refused(method),
        reason: 'failed: $method',
      );
    }
    expect(launchesSoFar(), before, reason: 'no spawn after a failed check');
    expect(LedgerView(desktop.profile).units(), running);
    expect(agentRows(desktop.profile), saved);
    head.writeAsBytesSync(original);
    final restored = (await desktop.checkWorkspace(folder.id)).workspace;
    expect(restored.availability, Availability.available);
    await echo(live, 'restored');
    await live.close();
    await live.waitExited(within: const Duration(minutes: 2));
  });

  for (final method in launches) {
    test(
      'E9 $method cannot use a later successful check after an await',
      () async {
        final path = method == Method.terminalOpen
            ? folder.path
            : testHostExecutable();
        await desktop.resolveFault(path, hang: true);
        final pending = expectLater(launch(method), refused(method));
        try {
          await waitHeld(path);
          final newer = (await desktop.checkWorkspace(folder.id)).workspace;
          expect(newer.availability, Availability.available);
          expect(newer.seq, greaterThan(folder.seq));
        } finally {
          await desktop.releaseResolve(path);
          await pending;
        }
        expect(LedgerView(desktop.profile).units(), isEmpty);
        expect(agentRows(desktop.profile).single['id'], agent.id);
      },
    );
  }

  test('E10 Root and saved subfolder', () async {
    final saved = agentRows(desktop.profile).single;
    expect(saved['workspace_id'], folder.id);
    expect(saved['target_path'], folder.path);
    expect(saved['target_identity'], folder.identity);
    final reports = fixtureReports(report);
    expect(
      reports.singleWhere((r) => r.containsKey('newCwd'))['newCwd'],
      folder.path,
    );
    expect(
      p.equals(
        reports.singleWhere((r) => r.containsKey('cwd'))['cwd'] as String,
        folder.path,
      ),
      isTrue,
    );
    for (final (profile, cwd) in [
      ('fixture', folder.path),
      ('override', checkout.path),
    ]) {
      final terminal = await shell(profile);
      expect(p.equals(decodedToken(terminal.text, 'CWD')!, cwd), isTrue);
      expect(
        LedgerView(desktop.profile).units().single['target_path'],
        folder.path,
      );
      await terminal.close();
      await terminal.waitExited(within: const Duration(minutes: 2));
    }
    expect(folder.id, isNot(checkout.id));
    expect(folder.membership?.kind, ProjectRowKind.folder);
    expect(folder.membership!.checkout, checkout.membership!.checkout);
    expect(folder.membership!.branch, 'main');
  });
}
