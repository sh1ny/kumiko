import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:host_protocol/host_protocol.dart';
import 'package:path/path.dart' as p;
import 'package:process_containment/process_containment.dart'
    show SpawnIdentityUnconfirmed;

import '../agent/agent_session.dart' show AgentDeadline;
import '../agent/tools/tool_service.dart';
import '../agent/codex/codex_auth_signal.dart';
import '../agent/codex/version_probe.dart';
import '../agent/native_version_probe.dart';
import '../agent/omp/version_probe.dart';
import '../agent/qualified_adapters.dart';
import '../host_extension.dart';
import '../host_faults.dart';
import '../host_options.dart';
import '../profiles/shell_detector.dart' show splitSearchPath;
import 'acp_agent_fixture.dart' show acpFixtureName, acpFixtureVersion;
import 'fixtures.dart';
import 'project_frame_process_table.dart';

void Function(String, String, {required bool created})? _codexTempFault(
  Map<String, String> env,
) {
  final fault = env['KUMIKO_TEST_CODEX_TEMP_FAULT'];
  if (fault == null) return null;
  final base = env['KUMIKO_TEST_CODEX_TEMP_BASE']!;
  return (path, id, {required created}) {
    if (created == (fault == 'occupied')) return;
    File(p.join(base, 'temp-fault-unit')).writeAsStringSync(path);
    switch (fault) {
      case 'occupied':
        Directory(path).createSync();
        File(p.join(path, 'not-owned')).writeAsStringSync('do not reclaim');
      case 'clean':
        throw ProcessException(
          'codex',
          const [],
          'injected clean spawn failure',
        );
      case 'unconfirmed':
        throw SpawnIdentityUnconfirmed(2147483647, id);
      default:
        throw ArgumentError.value(fault, 'Codex temp fault');
    }
  };
}

/// The test build's registrations (design D10): the `test.*` capabilities,
/// the `test/*` methods and the `--test-fixture` modes. Only
/// `tool/kumiko_host_test.dart` imports this library, so only the test
/// executable contains it.
class TestHostExtension implements HostExtension {
  TestHostExtension({
    this.options = const HostOptions(),
    this.qualifiedAdaptersOverride,
    this.toolDeliveryFailuresOverride,
    this.qualificationNativeHome,
    this.qualificationExecutable,
  });

  _TestOmpGrace? _ompGrace;
  _ReconcileHold? _reconcileHold;
  _HeldSettingsClock? _settingsClock;

  Future<T> runWithStartupHold<T>(Future<T> Function() run) {
    final hold = _reconcileHold;
    if (hold == null) return run();
    return runZoned(
      run,
      zoneSpecification: ZoneSpecification(
        createTimer: (self, parent, zone, duration, callback) =>
            identical(duration, hold.delay)
            ? hold.arm(callback)
            : parent.createTimer(zone, duration, callback),
      ),
    );
  }

  static Future<T> _awaitOmpClose<T>(Future<T> event, Duration _) => event;

  /// Options from `KUMIKO_TEST_*` variables, which make timing deterministic:
  /// `UNIT_CAP`, `RECONCILE_DELAY_MS`, `RETRY_DELAY_MS`,
  /// `RECONCILE_HELD` (`1` holds startup until `test/reconcile.release`),
  /// `SHUTDOWN_DEADLINE_MS`, `WORKSPACE_CAP`, `RESOLVE_TIMEOUT_MS`,
  /// `ATTACH_TIMEOUT_MS`, `SETTLE_DEADLINE_MS`, `CONSOLE_CLOSE_TIMEOUT_MS`,
  /// `READ_DEADLINE_MS`, `REVOKED_SECRETS_KEPT`, `DRAFT_DEADLINE_MS`,
  /// `DRAFT_OPEN_HELD` (`1` gates the first draft open until
  /// `test/draft.releaseOpen`); `KUMIKO_TEST_NO_LIFECYCLE=1` withholds the
  /// `lifecycle` capability.
  /// `KUMIKO_TEST_OMP_CLOSE_AWAITS_PEER=1` suspends the grace timer in
  /// tests with an outer hang guard and explicit terminal and process-exit events.
  /// `KUMIKO_TEST_OMP_CLOSE_MANUAL=1` uses the same waits but allows an
  /// integration test to expire them explicitly after native EOF.
  /// `KUMIKO_TEST_AGENT_STOP_HELD=1` holds the Stop deadline so a native
  /// fixture can release a completion barrier after its control ACK.
  /// `KUMIKO_TEST_NO_AGENT_STREAM_ORDER=1` plays an older host in Hello.
  /// `test/agent.holdRelay` holds a run's records from then on, before they
  /// are mapped and queued, until `test/agent.releaseRelay`;
  /// `test/agent.waitRelayHeld` waits until records wait in that hold.
  ///
  /// A test host runs a 2-minute draft deadline when `DRAFT_DEADLINE_MS` is
  /// missing: a hang guard, not a bound under test. A test that needs the
  /// deadline to fire calls `test/draft.expire` once the stage is
  /// acknowledged, and never sets a short `KUMIKO_TEST_DRAFT_DEADLINE_MS`: a
  /// short deadline also expires ordinary commits on a loaded machine.
  /// `KUMIKO_TEST_SHELL_PATH` replaces `PATH` for shell detection (entries
  /// split by the platform's path separator) and switches the well-known
  /// install locations off; `KUMIKO_TEST_SHELL_DIRS` lists them instead.
  /// `KUMIKO_TEST_RUNTIME_PATH` / `KUMIKO_TEST_RUNTIME_DIRS` independently
  /// override adapter detection using the same convention.
  /// `KUMIKO_TEST_SPAWN_IDENTITY` (`reaped`, `unconfirmed`, `forced-gone`)
  /// forces a POSIX spawn's start time read, `KUMIKO_TEST_KILL_WAIT_MS` the
  /// wait after a unit's last signal, and `KUMIKO_TEST_FAULTS` (fault names,
  /// comma-separated) turns faults on before reconciliation starts.
  ///
  /// `KUMIKO_TEST_PROJECT_FRAME_LEADERS=1` limits POSIX settlement scans
  /// to recorded leaders for E9's childless fixtures. That test cannot
  /// establish whether an escaped descendant would have been found.
  factory TestHostExtension.fromEnvironment(Map<String, String> env) {
    int? number(String name) => int.tryParse(env['KUMIKO_TEST_$name'] ?? '');
    Duration? millis(String name) {
      final n = number(name);
      return n == null ? null : Duration(milliseconds: n);
    }

    final separator = Platform.isWindows ? ';' : ':';
    final shellPath = env['KUMIKO_TEST_SHELL_PATH'];
    final runtimePath = env['KUMIKO_TEST_RUNTIME_PATH'];
    final candidates = env['KUMIKO_TEST_QUALIFIED_ADAPTERS'];
    final failures = env['KUMIKO_TEST_TOOL_DELIVERY_FAILURES'];
    final ompGrace = env['KUMIKO_TEST_OMP_CLOSE_MANUAL'] == '1'
        ? _TestOmpGrace()
        : null;
    final reconcileHold = env['KUMIKO_TEST_RECONCILE_HELD'] == '1'
        ? _ReconcileHold()
        : null;
    final stopClock = env['KUMIKO_TEST_AGENT_STOP_HELD'] == '1'
        ? _HeldStopClock()
        : null;
    final settingsClock = env['KUMIKO_TEST_AGENT_SETTINGS_HELD'] == '1'
        ? _HeldSettingsClock()
        : null;
    final extension = TestHostExtension(
      qualificationNativeHome: env['KUMIKO_TEST_CODEX_AUDIT_HOME'],
      qualificationExecutable:
          env['KUMIKO_TEST_CODEX_QUALIFICATION_EXECUTABLE'],
      toolDeliveryFailuresOverride: failures == null
          ? null
          : [
              for (final triple in jsonDecode(failures) as List)
                (
                  (triple as List)[0] as String,
                  triple[1] as String,
                  triple[2] as String,
                ),
            ],
      qualifiedAdaptersOverride: candidates == null
          ? [
              ...qualifiedAdapters,
              (acpFixtureName, acpFixtureVersion, const ['settings']),
            ]
          : [
              for (final triple in jsonDecode(candidates) as List)
                (
                  (triple as List)[0] as String,
                  triple[1] as String,
                  (triple[2] as List).cast<String>(),
                ),
            ],
      options: HostOptions(
        codexAuthSignatures: env['KUMIKO_TEST_CODEX_AUTH_SIGNATURES'] == null
            ? null
            : {
                for (final name in (jsonDecode(
                  env['KUMIKO_TEST_CODEX_AUTH_SIGNATURES'] ?? '[]',
                ) as List))
                  CodexAuthSignal.named(name as String) ??
                      (throw ArgumentError.value(
                        name,
                        'KUMIKO_TEST_CODEX_AUTH_SIGNATURES',
                        'unknown Codex signal',
                      )),
              },
        codexTempAclExitDeadline: null,
        codexTempBaseForTesting: env['KUMIKO_TEST_CODEX_TEMP_BASE'],
        codexTempFaultForTesting: _codexTempFault(env),
        disableCodexTempSweepForTesting:
            env['KUMIKO_TEST_CODEX_TEMP_BASE'] == null,
        codexProbeArgs: env['KUMIKO_TEST_CODEX_PROBE_ARGS'] == null
            ? null
            : (jsonDecode(env['KUMIKO_TEST_CODEX_PROBE_ARGS']!) as List)
                  .cast<String>(),
        ompProbeArgs: env['KUMIKO_TEST_OMP_PROBE_ARGS'] == null
            ? null
            : (jsonDecode(env['KUMIKO_TEST_OMP_PROBE_ARGS']!) as List)
                  .cast<String>(),
        runtimeSearchPath: runtimePath == null
            ? null
            : splitSearchPath(runtimePath, separator),
        runtimeWellKnownDirs: runtimePath == null
            ? null
            : splitSearchPath(env['KUMIKO_TEST_RUNTIME_DIRS'] ?? '', separator),
        shellSearchPath: shellPath == null
            ? null
            : splitSearchPath(shellPath, separator),
        shellWellKnownDirs: shellPath == null
            ? null
            : splitSearchPath(env['KUMIKO_TEST_SHELL_DIRS'] ?? '', separator),
        unitCap: number('UNIT_CAP') ?? HostOptions.defaultUnitCap,
        shutdownDeadline:
            millis('SHUTDOWN_DEADLINE_MS') ??
            HostOptions.defaultShutdownDeadline,
        reconcileDelay:
            reconcileHold?.delay ??
            millis('RECONCILE_DELAY_MS') ??
            Duration.zero,
        retryDelay: millis('RETRY_DELAY_MS') ?? Duration.zero,
        workspaceCap:
            number('WORKSPACE_CAP') ?? HostOptions.defaultWorkspaceCap,
        resolveTimeout:
            millis('RESOLVE_TIMEOUT_MS') ?? HostOptions.defaultResolveTimeout,
        attachTimeout:
            millis('ATTACH_TIMEOUT_MS') ?? HostOptions.defaultAttachTimeout,
        settleDeadline:
            millis('SETTLE_DEADLINE_MS') ?? HostOptions.defaultSettleDeadline,
        consoleCloseTimeout:
            millis('CONSOLE_CLOSE_TIMEOUT_MS') ??
            HostOptions.defaultConsoleCloseTimeout,
        limitOmpClose:
            ompGrace?.limit ??
            (env['KUMIKO_TEST_OMP_CLOSE_AWAITS_PEER'] == '1'
                ? _awaitOmpClose
                : const HostOptions().limitOmpClose),
        toolEndpointFault: env['KUMIKO_TEST_TOOL_ENDPOINT_FAULT'],
        revokedSecretsKept:
            number('REVOKED_SECRETS_KEPT') ??
            HostOptions.defaultRevokedSecretsKept,
        draftDeadline: millis('DRAFT_DEADLINE_MS') ?? _draftHangGuard,
        draftOpenHeld: env['KUMIKO_TEST_DRAFT_OPEN_HELD'] == '1',
        advertiseLifecycle: env['KUMIKO_TEST_NO_LIFECYCLE'] != '1',
        advertiseAgentStreamOrder:
            env['KUMIKO_TEST_NO_AGENT_STREAM_ORDER'] != '1',
        agentStopDeadline: stopClock?.arm,
        settingsTimer: settingsClock?.arm,
        postExitReadDeadline:
            millis('READ_DEADLINE_MS') ??
            HostOptions.defaultPostExitReadDeadline,
        spawnIdentityForTesting: _spawnIdentity(
          env['KUMIKO_TEST_SPAWN_IDENTITY'],
        ),
        killWait: millis('KILL_WAIT_MS'),
        fixtureScanTable: env['KUMIKO_TEST_PROJECT_FRAME_LEADERS'] == '1'
            ? ProjectFrameProcessTable.new
            : null,
        initialFaults: {
          for (final name in (env['KUMIKO_TEST_FAULTS'] ?? '').split(','))
            if (name.trim().isNotEmpty)
              TestFault.values.asNameMap()[name.trim()] ??
                  (throw ArgumentError.value(
                    name,
                    'KUMIKO_TEST_FAULTS',
                    'unknown fault',
                  )),
        },
      ),
    );
    extension._ompGrace = ompGrace;
    extension._reconcileHold = reconcileHold;
    extension._settingsClock = settingsClock;
    return extension;
  }

  static const Duration _draftHangGuard = Duration(minutes: 2);

  @override
  final HostOptions options;
  final String? qualificationNativeHome;
  final String? qualificationExecutable;

  @override
  final List<(String, String, List<String>)>? qualifiedAdaptersOverride;

  @override
  final List<(String, String, String)>? toolDeliveryFailuresOverride;

  @override
  Set<String> get capabilities => const {
    Capability.testUnits,
    Capability.testChannels,
    Capability.testFaults,
  };

  @override
  Future<int> runFixture(List<String> args) => runTestFixture(args);

  @override
  Future<Object?> handle(HostServices host, String method, Json params) async {
    switch (method) {
      case 'test/codex.temp.settled':
        EmptyParams.fromJson(params);
        await host.units.codexTemp?.waitForSettled();
        return const <String, Object?>{};
      case 'test/codex.audit.prepare':
        // Closed two-key allowlist: nothing else, including protected names or
        // budgets, can be supplied through this request.
        if (params.keys.any(
              (key) => key != 'auditProfile' && key != 'nativeSelection',
            ) ||
            (params.containsKey('auditProfile') &&
                params['auditProfile'] is! String) ||
            (params.containsKey('nativeSelection') &&
                params['nativeSelection'] is! String)) {
          throw RpcException(
            ErrorCode.invalidParams,
            'invalid audit preparation',
          );
        }
        final home = qualificationNativeHome;
        if (home == null) {
          throw RpcException(ErrorCode.methodNotAvailable, method);
        }
        return host.agents.prepareNativeHomeAuditForTesting(
          home,
          auditProfile: params['auditProfile'] as String? ?? 'default',
          nativeSelection: params['nativeSelection'] as String? ?? 'legacy',
        );
      case 'test/codex.probe':
        EmptyParams.fromJson(params);
        final executable = qualificationExecutable;
        if (executable == null) {
          throw RpcException(ErrorCode.methodNotAvailable, method);
        }
        return {
          'version': await probeCodexVersion(
            host.units,
            host.agents.profileDirectory,
            executable,
            options,
          ),
        };
      case 'test/omp.probe':
        EmptyParams.fromJson(params);
        final args = options.ompProbeArgs;
        if (args == null) {
          throw RpcException(ErrorCode.methodNotAvailable, method);
        }
        try {
          return {
            'version': await probeNativeVersion(
              host.units,
              host.agents.profileDirectory,
              [Platform.resolvedExecutable, ...args],
              options,
              runtimeName: 'OMP',
              parse: parseOmpVersion,
              environment: ompProbeEnvironment(Platform.environment),
            ),
          };
        } on NativeVersionProbeException catch (error) {
          throw RpcException(ErrorCode.adapterProtocol, error.message);
        }
      case Method.testUnitLaunch:
        final p = TestUnitLaunchParams.fromJson(params);
        final launched = await host.units.launch(
          target: p.target,
          kind: 'test',
          argv: [Platform.resolvedExecutable, '--test-fixture', p.fixture.name],
        );
        return TestUnitLaunchResult(launched.id).toJson();
      case Method.testUnitEnd:
        final p = TestUnitEndParams.fromJson(params);
        final outcome = await host.units.end(p.containmentId);
        return TestUnitEndResult(
          cleaned: outcome.cleaned,
          reason: outcome.reason,
        ).toJson();
      case Method.testAgentSettingsDeadlineState:
        EmptyParams.fromJson(params);
        return {'paused': host.agents.settingsPaused};
      case Method.testAgentSettingsDeadlineFire:
        EmptyParams.fromJson(params);
        return {'fired': _settingsClock?.fire() ?? false};
      case Method.testFaultSet:
        final p = TestFaultSetParams.fromJson(params);
        host.faults.set(p.fault, enabled: p.enabled);
        return <String, Object?>{};
      case Method.testResolveFault:
        final p = TestResolveFaultParams.fromJson(params);
        host.faults.setResolveFault(
          p.path,
          p.hang || p.delayMs != null
              ? ResolveFault(
                  delay: Duration(milliseconds: p.delayMs ?? 0),
                  hang: p.hang,
                  manualDeadline: p.hang && params['manualDeadline'] == true,
                )
              : null,
        );
        return <String, Object?>{};
      case Method.testResolveRelease:
        host.faults.releaseResolve(
          TestResolveReleaseParams.fromJson(params).path,
        );
        return <String, Object?>{};
      case 'test/resolve.expire':
        final path = params['path'];
        if (path is! String) {
          throw RpcException(ErrorCode.invalidParams, 'missing "path"');
        }
        host.terminals.workspaces.resolver.expire(path);
        return <String, Object?>{};
      case 'test/tools.state':
      case 'test/tools.grant':
      case 'test/tools.bind':
      case 'test/tools.fail':
      case 'test/tools.revoke':
        return _tools(host.tools, method, params);
      case 'test/terminal.stats':
        return {
          'activityReads': host.faults.activityReads,
          'inputBuffers': host.terminals.inputBufferSnapshot(),
        };
      case 'test/omp.expireGrace':
        EmptyParams.fromJson(params);
        return {'expired': _ompGrace?.expire() ?? 0};
      case 'test/reconcile.release':
        EmptyParams.fromJson(params);
        final hold = _reconcileHold;
        if (hold == null) {
          throw RpcException(ErrorCode.methodNotAvailable, method);
        }
        hold.release();
        return <String, Object?>{};
      case 'test/draft.stats':
        EmptyParams.fromJson(params);
        return host.agents.draftSnapshot();
      case 'test/draft.expire':
        EmptyParams.fromJson(params);
        return {'expired': host.agents.expireDrafts()};
      case 'test/draft.releaseOpen':
        EmptyParams.fromJson(params);
        return {'released': host.agents.releaseDraftOpen()};
      case 'test/agent.holdRelay':
        final p = AgentSessionParams.fromJson(params);
        host.agents.holdRelayForTesting(p.sessionId);
        return <String, Object?>{};
      case 'test/agent.releaseRelay':
        final p = AgentSessionParams.fromJson(params);
        host.agents.releaseRelayForTesting(p.sessionId);
        return <String, Object?>{};
      case 'test/agent.waitRelayHeld':
        final p = AgentSessionParams.fromJson(params);
        await host.agents.waitForRelayHeldForTesting(p.sessionId);
        return <String, Object?>{};
      case 'test/agent.waitRelayPause':
        final p = AgentSessionParams.fromJson(params);
        await host.agents.waitForRelayPauseForTesting(p.sessionId);
        return <String, Object?>{};
      case 'test/agent.stats':
        if (params.keys.any(
          (key) => key != 'secretScanRoots' && key != 'secretScanSessionId',
        )) {
          throw RpcException(ErrorCode.invalidParams, 'invalid test stats key');
        }
        final scanRoots = params['secretScanRoots'];
        final scanSession = params['secretScanSessionId'];
        if (scanRoots != null &&
            (scanRoots is! List ||
                scanRoots.any((root) => root is! String) ||
                scanSession is! String)) {
          throw RpcException(
            ErrorCode.invalidParams,
            'invalid test secret scan',
          );
        }
        return {
          'sessions': host.agents.snapshot(),
          'heldResolutions': host.faults.heldResolutions,
          'hungResolutions': host.terminals.workspaces.resolver.hung,
          'queuedResolutions': host.terminals.workspaces.resolver.queued,
          'startedResolutions': host.terminals.workspaces.resolver.started,
          if (scanRoots != null)
            'secretAudit': await host.agents.auditToolFilesForTesting(
              scanSession! as String,
              [for (final root in scanRoots as List) root as String],
            ),
        };
      case Method.testChannelOpen:
        final p = TestChannelOpenParams.fromJson(params);
        final channel = host.connection.openOutbound();
        final producer = _producers[channel.id] = _Producer(channel);
        unawaited(producer.run(p.rateBytesPerSec, p.writeBytes));
        return TestChannelOpenResult(channel.id).toJson();
      case Method.testChannelStats:
        final p = TestChannelStatsParams.fromJson(params);
        final producer = _producers[p.channel];
        if (producer == null) {
          throw RpcException(
            ErrorCode.invalidParams,
            'no test channel ${p.channel}',
          );
        }
        return TestChannelStatsResult(
          producedBytes: producer.produced,
          sentBytes: producer.channel.sentBytes,
          queuedBytes: producer.channel.queuedBytes,
        ).toJson();
    }
    throw RpcException(ErrorCode.methodNotAvailable, method);
  }

  /// Test channels' producers by channel id, for `test/channel.stats`.
  final Map<int, _Producer> _producers = {};
}

/// Holds one startup timer by matching its duration by identity. A non-const
/// duration gives this timer its own identity without affecting other timers.
final class _ReconcileHold implements Timer {
  final delay = Duration(microseconds: 1);
  void Function()? _callback;
  bool _armed = false;
  int _tick = 0;

  Timer arm(void Function() callback) {
    if (_armed) throw StateError('startup reconciliation was already held');
    _armed = true;
    _callback = callback;
    return this;
  }

  void release() {
    if (!_armed) throw StateError('startup reconciliation is not held');
    final callback = _callback;
    if (callback == null) return;
    _callback = null;
    _tick = 1;
    callback();
  }

  @override
  bool get isActive => _callback != null;

  @override
  int get tick => _tick;

  @override
  void cancel() => _callback = null;
}

final class _TestOmpGrace {
  final _blocked = <Completer<Never>>{};

  Future<T> limit<T>(Future<T> event, Duration _) async {
    final release = Completer<Never>();
    _blocked.add(release);
    try {
      return await Future.any<T>([event, release.future]);
    } finally {
      _blocked.remove(release);
    }
  }

  int expire() {
    final pending = _blocked.where((wait) => !wait.isCompleted).toList();
    for (final wait in pending) {
      wait.completeError(TimeoutException('manually expired OMP close grace'));
    }
    return pending.length;
  }
}

SpawnIdentityForTesting? _spawnIdentity(String? value) => switch (value) {
  null || '' => null,
  'reaped' => SpawnIdentityForTesting.reaped,
  'unconfirmed' => SpawnIdentityForTesting.unconfirmed,
  'forced-gone' => SpawnIdentityForTesting.forcedGone,
  _ => throw ArgumentError.value(
    value,
    'KUMIKO_TEST_SPAWN_IDENTITY',
    'expected reaped, unconfirmed or forced-gone',
  ),
};

/// The source of one test channel.
class _Producer {
  _Producer(this.channel);

  final ChannelWriter channel;

  /// Bytes read from the source so far.
  int produced = 0;

  /// Writes byte `i % 251` at stream offset `i` in writes of at most
  /// [chunk] bytes, at about [rate] bytes per second (unthrottled when
  /// [rate] is 0). The source is read only once the writer has room, and no
  /// more than that room, so a channel without credit stops its source and
  /// the host holds at most a window of it unsent (design D7).
  Future<void> run(int rate, int chunk) async {
    final clock = Stopwatch()..start();
    try {
      while (true) {
        await channel.ready;
        final n = math.min(chunk, channel.room);
        final bytes = Uint8List(n);
        for (var i = 0; i < n; i++) {
          bytes[i] = (produced + i) % 251;
        }
        produced += n;
        channel.write(bytes).ignore();
        if (rate > 0) {
          final due = Duration(microseconds: produced * 1000000 ~/ rate);
          final wait = due - clock.elapsed;
          if (wait > Duration.zero) await Future<void>.delayed(wait);
        }
      }
    } on ChannelClosedException {
      // The desktop closed the channel, or the connection ended.
    }
  }
}

final class _HeldSettingsClock {
  final _pending = <_HeldSettingsTimer>{};

  Timer arm(Duration duration, void Function() fire) {
    final timer = _HeldSettingsTimer(this, fire);
    _pending.add(timer);
    return timer;
  }

  bool fire() {
    final ready = _pending.toList();
    for (final timer in ready) {
      if (!timer.isActive) continue;
      timer._tick = 1;
      timer.cancel();
      timer.callback();
    }
    return ready.isNotEmpty;
  }
}

final class _HeldSettingsTimer implements Timer {
  _HeldSettingsTimer(this.owner, this.callback);
  final _HeldSettingsClock owner;
  final void Function() callback;
  int _tick = 0;

  @override
  bool get isActive => owner._pending.contains(this);

  @override
  int get tick => _tick;

  @override
  void cancel() => owner._pending.remove(this);
}

final class _HeldStopClock {
  final _pending = <void Function()>{};

  AgentDeadline arm(Duration duration, void Function() fire) {
    _pending.add(fire);
    return _HeldStopDeadline(() => _pending.remove(fire));
  }
}

final class _HeldStopDeadline implements AgentDeadline {
  const _HeldStopDeadline(this._cancel);
  final void Function() _cancel;

  @override
  void cancel() => _cancel();
}

/// Grants a test registered through `test/tools.grant`, by id.
final Map<String, ToolGrant> _testGrants = {};

/// `test/tools.*`: register, bind, fail and revoke grants directly on the
/// host's tool service, and read its endpoint state. Stands in for what
/// `AgentService` does for a live session (task 5.2).
Object? _tools(ToolService tools, String method, Json params) {
  ToolGrant grant() =>
      _testGrants[params['id']] ??
      (throw RpcException(ErrorCode.invalidParams, 'no test grant'));
  switch (method) {
    case 'test/tools.state':
      return {
        'available': tools.endpointAvailable,
        'endpoint': tools.endpoint,
        'reason': tools.unavailableReason,
        'unauthenticated': tools.unauthenticatedCount,
        'authenticated': tools.authenticatedCount,
        'pendingBindings': tools.pendingBindingCount,
        'authFailures': tools.authFailureCount,
        'grants': {
          for (final e in _testGrants.entries)
            e.key: {
              'live': e.value.isLive,
              'everAuthenticated': e.value.everAuthenticated,
              'everCalled': e.value.everCalled,
            },
        },
      };
    case 'test/tools.grant':
      final id = 'g${_testGrants.length + 1}';
      final g = tools.register(
        target: params['target'] as String? ?? Directory.current.path,
        role: ToolRole.coding,
        runtime: 'claude-code',
        profile: 'test',
      );
      _testGrants[id] = g;
      if (params['bind'] == true) {
        g
          ..setAdapter('fixture-adapter', '1.0.0')
          ..bind('rec-$id');
      }
      return {'id': id, 'secret': g.secret};
    case 'test/tools.bind':
      grant()
        ..setAdapter('fixture-adapter', '1.0.0')
        ..bind(params['recordId'] as String? ?? 'rec-${params['id']}');
      return <String, Object?>{};
    case 'test/tools.fail':
      grant().fail('test');
      return <String, Object?>{};
    case 'test/tools.revoke':
      grant().revoke();
      return <String, Object?>{};
  }
  throw RpcException(ErrorCode.methodNotAvailable, method);
}
