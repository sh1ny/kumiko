import 'package:host_protocol/host_protocol.dart' show TestFault;
import 'package:process_containment/process_containment.dart' show ProcessTable;

import 'agent/acp/acp_client.dart' show AcpSettingsTimer;
import 'agent/agent_session.dart' show AgentDeadlineFactory;
import 'agent/codex/codex_auth_signal.dart';
import 'agent/codex/codex_auth_signatures.dart';

/// How a test build forces the outcome of a POSIX unit's start time read
/// (#18, fix-spawn-exit-race design D4).
enum SpawnIdentityForTesting {
  /// The spawn awaits the unit's exit before the read.
  reaped,

  /// The read finds no process, and the probe finds one at the pid.
  unconfirmed,

  /// The read finds no process, and the probe answers `ESRCH` for a live
  /// unit.
  forcedGone,
}

/// Builds a process table for one test fixture's recorded leader.
typedef FixtureScanTable = ProcessTable Function(
  ProcessTable nativeTable,
  int pid,
  int startTime,
);

/// Host settings. The release host uses the defaults; a test build can change
/// them to make timing deterministic.
class HostOptions {
  /// Version/OS are provenance, never a runtime-version classifier gate.
  /// An unknown signal name is a registry defect and is refused.
  static Set<CodexAuthSignal> projectCodexAuthSignatures(
    List<(String, String, String)> observations,
  ) => {
    for (final row in observations)
      CodexAuthSignal.named(row.$3) ??
          (throw ArgumentError.value(row.$3, 'signal', 'unknown Codex signal')),
  };

  const HostOptions({
    this.unitCap = defaultUnitCap,
    this.shutdownDeadline = defaultShutdownDeadline,
    this.reconcileDelay = Duration.zero,
    this.retryDelay = Duration.zero,
    this.workspaceCap = defaultWorkspaceCap,
    this.resolveTimeout = defaultResolveTimeout,
    this.shellSearchPath,
    this.shellWellKnownDirs,
    this.runtimeSearchPath,
    this.runtimeWellKnownDirs,
    this.attachTimeout = defaultAttachTimeout,
    this.settleDeadline = defaultSettleDeadline,
    this.consoleCloseTimeout = defaultConsoleCloseTimeout,
    this.postExitReadDeadline = defaultPostExitReadDeadline,
    this.limitOmpClose = _timeLimit,
    this.toolEndpointFault,
    this.revokedSecretsKept = defaultRevokedSecretsKept,
    this.draftDeadline = defaultDraftDeadline,
    this.draftOpenHeld = false,
    this.advertiseLifecycle = true,
    this.advertiseAgentStreamOrder = true,
    this.agentStopDeadline,
    this.settingsTimeout = const Duration(seconds: 60),
    this.settingsTimer,
    this.codexProbeArgs,
    this.codexTempAclExitDeadline = const Duration(seconds: 30),
    this.codexTempBaseForTesting,
    this.codexTempFaultForTesting,
    this.disableCodexTempSweepForTesting = false,
    this.ompProbeArgs,
    this.spawnIdentityForTesting,
    this.killWait,
    this.fixtureScanTable,
    this.initialFaults = const {},
    // Keep the existing public named override while storing its nullable sentinel.
    Set<CodexAuthSignal>? codexAuthSignatures,
    // ignore: prefer_initializing_formals
  }) : _codexAuthSignatures = codexAuthSignatures;

  /// Secrets of revoked tool grants still redacted from adapter text.
  static const int defaultRevokedSecretsKept = 32;

  /// Concurrent units per host (design D4, Resource Bounds).
  static const int defaultUnitCap = 64;

  /// Total time to end units and exit after the desktop is lost.
  static const Duration defaultShutdownDeadline = Duration(seconds: 30);

  /// Workspaces per profile (design D4).
  static const int defaultWorkspaceCap = 64;

  /// How long a folder resolution may take (design D5).
  static const Duration defaultResolveTimeout = Duration(seconds: 5);

  /// A terminal not attached within this is closed (design D4).
  static const Duration defaultAttachTimeout = Duration(seconds: 10);

  /// The overall settlement deadline of a terminal's end (Resource Bounds).
  static const Duration defaultSettleDeadline = Duration(seconds: 30);

  /// How long `ClosePseudoConsole` may take before it becomes a pending
  /// console cleanup (design D3).
  static const Duration defaultConsoleCloseTimeout = Duration(seconds: 5);

  /// Active reading time a PTY gets to reach end of output after its shell
  /// exited (design D5).
  static const Duration defaultPostExitReadDeadline = Duration(seconds: 1);

  /// How long one draft operation may take before the store counts as not
  /// responding (app-exit-and-reopen design D4, ADR 0014 decision 14).
  static const Duration defaultDraftDeadline = Duration(seconds: 5);

  /// Folder resolutions that may run at once (design D5).
  static const int resolveSlots = 4;

  final int unitCap;
  final int workspaceCap;
  final Duration resolveTimeout;
  final Duration shutdownDeadline;

  /// The directories shell detection searches instead of `PATH` (tests only).
  final List<String>? shellSearchPath;

  /// The install locations shell detection searches after the path; empty
  /// disables them (tests only).
  final List<String>? shellWellKnownDirs;

  /// Independent runtime detection search overrides for test hosts.
  final List<String>? runtimeSearchPath;
  final List<String>? runtimeWellKnownDirs;

  final Duration attachTimeout;
  final Duration settleDeadline;
  final Duration consoleCloseTimeout;
  final Duration postExitReadDeadline;

  /// Test fixtures can await real peer events without testing the production
  /// close grace clock.
  final Future<T> Function<T>(Future<T>, Duration) limitOmpClose;
  static Future<T> _timeLimit<T>(Future<T> event, Duration budget) =>
      event.timeout(budget);

  /// Makes creating the tool endpoint fail with this cause (tests only).
  final String? toolEndpointFault;

  /// How many revoked secrets stay redacted; each run always redacts its own.
  final int revokedSecretsKept;

  /// The deadline of one draft operation.
  final Duration draftDeadline;

  /// Gates the first draft worker's open until it is released (tests only).
  final bool draftOpenHeld;

  /// Whether `hello` offers the `lifecycle` capability; a test build turns it
  /// off to play a host that predates it.
  final bool advertiseLifecycle;
  final bool advertiseAgentStreamOrder;

  /// Replaces the Stop clock in test builds using a native completion gate.
  final AgentDeadlineFactory? agentStopDeadline;

  /// Active time allowed for one native Claude settings request.
  final Duration settingsTimeout;

  /// Test clock for settings; ACP pauses it during notification consumption.
  final AcpSettingsTimer? settingsTimer;

  /// Test entry-point only: overrides probe argv, never executable or containment.
  /// Release does not read candidate environment variables.
  final List<String>? codexProbeArgs;

  /// Allow Windows PowerShell to load its ACL APIs within a dedicated bound.
  /// Integration tests wait for its real exit instead of racing that clock.
  final Duration? codexTempAclExitDeadline;

  final String? codexTempBaseForTesting;
  final void Function(String unitPath, String id, {required bool created})?
  codexTempFaultForTesting;
  final bool disableCodexTempSweepForTesting;
  final List<String>? ompProbeArgs;

  final Set<CodexAuthSignal>? _codexAuthSignatures;

  /// Confirmed Codex sign-in signals across every admitted runtime version.
  /// Only the test entrypoint may supply candidate overrides.
  Set<CodexAuthSignal> get codexAuthSignatures =>
      _codexAuthSignatures ??
      projectCodexAuthSignatures(confirmedCodexAuthSignatures);

  /// Extra wait at the start of reconciliation (tests only).
  final Duration reconcileDelay;

  /// Extra wait inside a cleanup retry (tests only).
  final Duration retryDelay;

  /// Forces the start time read of POSIX spawns (tests only).
  final SpawnIdentityForTesting? spawnIdentityForTesting;

  /// The wait for a POSIX unit's exit after its last signal when the host
  /// ends it; null keeps the unit's own default (tests only).
  final Duration? killWait;

  /// Optionally limits a test settlement scan to the fixture's leader.
  final FixtureScanTable? fixtureScanTable;

  /// Faults on from the start, before reconciliation runs (tests only).
  final Set<TestFault> initialFaults;
}
