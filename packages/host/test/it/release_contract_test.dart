import 'dart:convert';
import 'dart:io';

import 'package:host/src/host.dart' show HostExit;
import 'package:host_protocol/host_protocol.dart';
import 'package:process_containment/process_containment.dart';
import 'package:test/test.dart';

import 'support/harness.dart';
import 'support/agent_support.dart';
import 'support/terminal_support.dart' show rpcFailure;
import 'support/codex_support.dart' show NativeFixture, codexCaps;

/// Every file under [dir] with its bytes, so any write is visible.
Map<String, String> snapshot(Directory dir) {
  final out = <String, String>{};
  for (final e in dir.listSync(recursive: true, followLinks: false)) {
    final rel = e.path.substring(dir.path.length);
    out[rel] = e is File ? base64.encode(e.readAsBytesSync()) : 'dir';
  }
  return out;
}

/// The release contract (design D10): the release executable carries no test
/// capability, no `test/*` method and no `--test-fixture` mode, and still
/// serves `--unit-exec`.
void main() {
  setUpAll(buildReleaseHost);

  late Directory profile;
  late Directory cwd;

  setUp(() {
    profile = tempDir('release_profile_');
    cwd = tempDir('release_cwd_');
  });

  tearDown(() async {
    await deleteTree(profile);
    await deleteTree(cwd);
  });

  test('Codex audit budget: release refuses preset environment and budget-bearing diagnostics', () async {
    final session = await HostLauncher(
      executable: releaseHostExecutable(),
      profileDir: profile.path,
      capabilities: testCapabilities,
      environment: {
        'KUMIKO_TEST_CODEX_AUDIT_PROFILE': 'large-native-home',
        'KUMIKO_TEST_CODEX_AUDIT_HOME': cwd.path,
        'KUMIKO_TEST_CODEX_AUDIT_MAX_TOTAL_BYTES': '536870912',
      },
    ).start();
    try {
      expect(
        session.hello.capabilities.where((c) => c.startsWith('test.')),
        isEmpty,
      );
      for (final preset in ['default', 'large-native-home']) {
        for (final method in ['test/codex.audit.prepare', 'test/agent.stats']) {
          expect(
            await failureReason(
              () => session.connection.request(method, {
                'auditProfile': preset,
                'maxFiles': 4096,
                'maxFileBytes': 256 * 1024 * 1024,
                'maxTotalBytes': 512 * 1024 * 1024,
                'secretScanSessionId': 'absent',
                'secretScanRoots': [cwd.path],
              }),
            ),
            ErrorCode.methodNotAvailable,
          );
        }
      }
      expect(LedgerView(profile).units(), isEmpty);
    } finally {
      await session.quit();
    }
  });

  test('Codex changed artifacts: binding release refuses selection environment and selection-bearing diagnostics', () async {
    final session = await HostLauncher(
      executable: releaseHostExecutable(),
      profileDir: profile.path,
      capabilities: testCapabilities,
      environment: {
        'KUMIKO_TEST_CODEX_AUDIT_NATIVE_SELECTION': 'changed-artifacts-v1',
        'KUMIKO_TEST_CODEX_NATIVE_SELECTION': 'changed-artifacts-v1',
        'KUMIKO_TEST_CODEX_AUDIT_HOME': cwd.path,
      },
    ).start();
    try {
      expect(
        session.hello.capabilities.where((c) => c.startsWith('test.')),
        isEmpty,
      );
      expect(
        session.hello.capabilities.where(
          (c) => c.toLowerCase().contains('audit'),
        ),
        isEmpty,
      );
      for (final selection in ['legacy', 'changed-artifacts-v1']) {
        for (final method in ['test/codex.audit.prepare', 'test/agent.stats']) {
          expect(
            await failureReason(
              () => session.connection.request(method, {
                'nativeSelection': selection,
                'auditProfile': 'default',
                'secretScanSessionId': 'absent',
                'secretScanRoots': [cwd.path],
              }),
            ),
            ErrorCode.methodNotAvailable,
          );
        }
      }
      expect(LedgerView(profile).units(), isEmpty);
      expect(snapshot(cwd), isEmpty, reason: 'no native-home metadata read');
    } finally {
      await session.quit();
    }
  });

  test('Codex normal home: binding release refuses the v2 selection environment and selection-bearing diagnostics', () async {
    final session = await HostLauncher(
      executable: releaseHostExecutable(),
      profileDir: profile.path,
      capabilities: testCapabilities,
      environment: {
        'KUMIKO_TEST_CODEX_AUDIT_NATIVE_SELECTION': 'changed-artifacts-v2',
        'KUMIKO_TEST_CODEX_NATIVE_SELECTION': 'changed-artifacts-v2',
        'KUMIKO_TEST_CODEX_AUDIT_HOME': cwd.path,
      },
    ).start();
    try {
      expect(
        session.hello.capabilities.where((c) => c.startsWith('test.')),
        isEmpty,
      );
      expect(
        session.hello.capabilities.where(
          (c) => c.toLowerCase().contains('audit'),
        ),
        isEmpty,
      );
      for (final selection in ['legacy', 'changed-artifacts-v2']) {
        for (final method in ['test/codex.audit.prepare', 'test/agent.stats']) {
          expect(
            await failureReason(
              () => session.connection.request(method, {
                'nativeSelection': selection,
                'auditProfile': 'default',
                'secretScanSessionId': 'absent',
                'secretScanRoots': [cwd.path],
              }),
            ),
            ErrorCode.methodNotAvailable,
          );
        }
      }
      expect(LedgerView(profile).units(), isEmpty);
      expect(snapshot(cwd), isEmpty, reason: 'no native-home metadata read');
    } finally {
      await session.quit();
    }
  });

  test('Codex native sockets: binding release refuses the v3 selection environment and selection-bearing diagnostics', () async {
    final session = await HostLauncher(
      executable: releaseHostExecutable(),
      profileDir: profile.path,
      capabilities: testCapabilities,
      environment: {
        'KUMIKO_TEST_CODEX_AUDIT_NATIVE_SELECTION': 'changed-artifacts-v3',
        'KUMIKO_TEST_CODEX_NATIVE_SELECTION': 'changed-artifacts-v3',
        'KUMIKO_TEST_CODEX_AUDIT_HOME': cwd.path,
      },
    ).start();
    try {
      expect(
        session.hello.capabilities.where((c) => c.startsWith('test.')),
        isEmpty,
      );
      expect(
        session.hello.capabilities.where(
          (c) => c.toLowerCase().contains('audit'),
        ),
        isEmpty,
      );
      for (final selection in ['legacy', 'changed-artifacts-v3']) {
        for (final method in ['test/codex.audit.prepare', 'test/agent.stats']) {
          expect(
            await failureReason(
              () => session.connection.request(method, {
                'nativeSelection': selection,
                'auditProfile': 'default',
                'secretScanSessionId': 'absent',
                'secretScanRoots': [cwd.path],
              }),
            ),
            ErrorCode.methodNotAvailable,
          );
        }
      }
      expect(LedgerView(profile).units(), isEmpty);
      expect(snapshot(cwd), isEmpty, reason: 'no native-home metadata read');
    } finally {
      await session.quit();
    }
  });

  test('Codex removed entries: binding release refuses the v4 selection environment and selection-bearing diagnostics', () async {
    final session = await HostLauncher(
      executable: releaseHostExecutable(),
      profileDir: profile.path,
      capabilities: testCapabilities,
      environment: {
        'KUMIKO_TEST_CODEX_AUDIT_NATIVE_SELECTION': 'changed-artifacts-v4',
        'KUMIKO_TEST_CODEX_NATIVE_SELECTION': 'changed-artifacts-v4',
        'KUMIKO_TEST_CODEX_AUDIT_HOME': cwd.path,
      },
    ).start();
    try {
      expect(
        session.hello.capabilities.where((c) => c.startsWith('test.')),
        isEmpty,
      );
      expect(
        session.hello.capabilities.where(
          (c) => c.toLowerCase().contains('audit'),
        ),
        isEmpty,
      );
      for (final selection in ['legacy', 'changed-artifacts-v4']) {
        for (final method in ['test/codex.audit.prepare', 'test/agent.stats']) {
          expect(
            await failureReason(
              () => session.connection.request(method, {
                'nativeSelection': selection,
                'auditProfile': 'default',
                'secretScanSessionId': 'absent',
                'secretScanRoots': [cwd.path],
              }),
            ),
            ErrorCode.methodNotAvailable,
          );
        }
      }
      expect(LedgerView(profile).units(), isEmpty);
      expect(snapshot(cwd), isEmpty, reason: 'no native-home metadata read');
    } finally {
      await session.quit();
    }
  });

  test('release host advertises no test caps; every test method and fixture '
      'refused', () async {
    // The desktop asks for every test capability.
    final launcher = HostLauncher(
      executable: releaseHostExecutable(),
      profileDir: profile.path,
      capabilities: testCapabilities,
    );
    final session = await launcher.start();
    try {
      expect(
        session.hello.capabilities.where((c) => c.startsWith('test.')),
        isEmpty,
        reason: 'hello advertised ${session.hello.capabilities}',
      );
      expect(
        session.hello.capabilities,
        containsAll([Capability.workbench, Capability.projectFrame]),
        reason: 'the release host serves the project frame and workbench',
      );

      final calls = <String, Object>{
        'test/codex.probe': <String, Object?>{},
        'test/codex.audit.prepare': <String, Object?>{},
        'test/agent.stats': {
          'secretScanSessionId': 'unavailable',
          'secretScanRoots': [cwd.path],
        },
        'test/agent.waitRelayPause': {'sessionId': 'unavailable'},
        'test/agent.holdRelay': {'sessionId': 'unavailable'},
        'test/agent.releaseRelay': {'sessionId': 'unavailable'},
        'test/agent.waitRelayHeld': {'sessionId': 'unavailable'},
        'test/draft.stats': <String, Object?>{},
        'test/draft.expire': <String, Object?>{},
        'test/draft.releaseOpen': <String, Object?>{},
        Method.testUnitLaunch: TestUnitLaunchParams(
          target: cwd.path,
          fixture: TestFixture.sleeper,
        ).toJson(),
        Method.testUnitEnd: TestUnitEndParams('no-such-unit').toJson(),
        Method.testChannelOpen: const TestChannelOpenParams(0).toJson(),
        Method.testChannelStats: const TestChannelStatsParams(1).toJson(),
        Method.testFaultSet: TestFaultSetParams(
          TestFault.killFails,
          enabled: true,
        ).toJson(),
        Method.testResolveFault: const TestResolveFaultParams(
          '/x',
          hang: true,
        ).toJson(),
        Method.testResolveRelease: const TestResolveReleaseParams('/x')
            .toJson(),
      };
      for (final entry in calls.entries) {
        expect(
          await failureReason(
            () => session.connection.request(entry.key, entry.value),
          ),
          ErrorCode.methodNotAvailable,
          reason: entry.key,
        );
      }

      // Nothing started: no ledger row, no process in the target.
      expect(LedgerView(profile).units(), isEmpty);
      expect(readReports(cwd), isEmpty);
    } finally {
      await session.quit();
    }

    // Every fixture variant is a usage error that starts and touches nothing,
    // against a profile a release host has used.
    final before = snapshot(profile);
    for (final variant in [
      ['tree'],
      ['escaper'],
      ['sleeper'],
      ['stubborn'],
      ['acp-agent'],
      ['codex-agent'],
      ['qualification-mcp-env', '--report', '${cwd.path}/forbidden.json'],
      ['lock-holder', profile.path],
    ]) {
      final result = await Process.run(releaseHostExecutable(), [
        '--test-fixture',
        ...variant,
      ], workingDirectory: cwd.path).timeout(const Duration(seconds: 20));

      expect(result.exitCode, HostExit.usage, reason: variant.join(' '));
      expect(
        result.stderr as String,
        contains('usage'),
        reason: variant.join(' '),
      );
      expect(result.stdout, isEmpty, reason: variant.join(' '));
      expect(
        cwd.listSync(),
        isEmpty,
        reason: '${variant.join(' ')} wrote or started something',
      );
      expect(
        snapshot(profile),
        before,
        reason: '${variant.join(' ')} changed the profile',
      );
    }

    // No fixture took the lock either: the profile is still free.
    await withStore(profile, (store) {});
  });

  test(
    'release ignores qualification override environment for ordinary Continue',
    () async {
      await buildTestHost();
      final desktop = await Desktop.start(
        profile,
        capabilities: {...testCapabilities, Capability.agent},
        environment: {'KUMIKO_TEST_RUNTIME_PATH': ''},
      );
      late String id;
      late Json row;
      try {
        await desktop.waitState();
        final workspace = await desktop.openWorkspace(cwd.path);
        await saveAgentFixture(
          desktop,
          cwd,
          script: {
            'agentCapabilities': {
              'loadSession': true,
              'sessionCapabilities': {'resume': <String, Object?>{}},
            },
          },
        );
        final peer = AgentPeer(desktop);
        await peer.start(workspace.workspace.id);
        id = peer.id;
        await peer.attach();
        row = agentRows(profile).single;
        await peer.close();
      } finally {
        await desktop.dispose();
      }
      final session = await HostLauncher(
        executable: releaseHostExecutable(),
        profileDir: profile.path,
        capabilities: {
          Capability.agent,
          Capability.workbench,
          Capability.projectFrame,
        },
        environment: {
          'KUMIKO_TEST_QUALIFIED_ADAPTERS':
              '[["scripted-acp","test-only",["load","resume"]]]',
        },
      ).start();
      try {
        await session.connection.request(
          Method.workspaceOpen,
          WorkspaceOpenParams(cwd.path).toJson(),
        );
        final error = await rpcFailure(
          session.connection.request(
            Method.agentContinue,
            AgentSessionParams(id),
          ),
        );
        expect(error.reason, ErrorCode.resumeUnavailable);
        expect(error.data['resumeReason'], 'not-qualified');
        expect(agentRows(profile).single, row);
        expect(LedgerView(profile).units(), isEmpty);
      } finally {
        await session.quit();
      }
    },
  );

  test('release ignores native probe and auth candidate overrides', () async {
    await buildTestHost();
    final f = NativeFixture(profile, cwd);
    await f.open();
    await f.desktop.dispose();
    final session = await HostLauncher(
      executable: releaseHostExecutable(),
      profileDir: profile.path,
      capabilities: {
        Capability.workbench,
        Capability.projectFrame,
        ...codexCaps,
      },
      environment: {
        'KUMIKO_TEST_CODEX_PROBE_ARGS': jsonEncode([
          '--test-fixture',
          'codex-agent',
          '--script',
          f.scriptFile.path,
          '--probe',
        ]),
        'KUMIKO_TEST_CODEX_AUTH_SIGNATURES':
            '["account-unauthenticated","turn-http-401"]',
      },
    ).start();
    try {
      await session.connection.request(
        Method.projectCheck,
        ProjectCheckParams(f.workspace).toJson(),
      );
      final error = await rpcFailure(
        session.connection.request(Method.agentStart, {
          'workspaceId': f.workspace,
          'runtimeProfileId': 'native',
        }),
      );
      expect(error.reason, ErrorCode.adapterProtocol);
      expect(error.message, contains('probe exited'));
      expect(f.report.existsSync(), false);
      expect(LedgerView(profile).units(), isEmpty);
      expect(agentRows(profile), isEmpty);
    } finally {
      await session.quit();
    }
  });

  group('unit-exec', () {
    final skip = Platform.isWindows ? 'unit-exec is POSIX only' : null;

    test(
      'release host runs a benign helper: pid, session, exit code, marker',
      () async {
        const unit = 'contract-unit-1';
        final process = await Process.start(releaseHostExecutable(), [
          '--unit-exec',
          unit,
          '--',
          '/bin/sh',
          '-c',
          r'echo "$$ $KUMIKO_UNIT"; read answer; exit 7',
        ]);
        addTearDown(process.kill);
        process.stderr.drain<void>();
        final line = await process.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .first
            .timeout(const Duration(seconds: 20));

        final fields = line.split(' ');
        expect(int.parse(fields[0]), process.pid, reason: 'pid preserved');
        expect(fields[1], unit, reason: 'KUMIKO_UNIT set');
        expect(
          sessionIdOf(process.pid),
          process.pid,
          reason: 'session id equals pid',
        );

        process.stdin.writeln('go');
        await process.stdin.close();
        expect(
          await process.exitCode.timeout(const Duration(seconds: 20)),
          7,
          reason: 'exit code propagates',
        );
      },
      skip: skip,
    );
  });
}
