import 'dart:async';
import 'dart:io';

import 'package:host_protocol/host_protocol.dart';
import 'package:process_containment/process_containment.dart';

import 'agent/agent_outbound.dart';
import 'agent/agent_service.dart';
import 'agent/draft_store.dart';
import 'agent/runtime_profile_service.dart';
import 'agent/tools/tool_endpoint.dart';
import 'agent/tools/tool_service.dart';
import 'cleanup_service.dart';
import 'codex_private_temp.dart';
import 'host_extension.dart';
import 'host_faults.dart';
import 'host_log.dart';
import 'host_options.dart';
import 'ledger.dart';
import 'profiles/profile_service.dart';
import 'profile_lock.dart';
import 'settler.dart';
import 'store/store.dart';
import 'store/store_error.dart';
import 'terminal/terminal_service.dart';
import 'unit_manager.dart';
import 'workbench_service.dart';
import 'workspace_resolver.dart';
import 'workspace_service.dart';

/// The version the host reports in `hello`.
const String hostVersion = '0.1.0';

/// Exit codes of the host.
abstract final class HostExit {
  /// The connection to the desktop ended normally.
  static const int ok = 0;

  /// The profile or store could not be used; `hello` said why.
  static const int startFailed = 2;

  /// Bad command line.
  static const int usage = 64;

  /// The desktop broke the wire contract.
  static const int protocolViolation = 65;

  /// Pending control passed its bound: the desktop counts as lost.
  static const int controlOverflow = 66;

  /// Anything else that ended the connection, such as a failed write.
  static const int connectionFailed = 67;
}

/// A start that failed in a way `hello` reports.
class _StartFailure {
  _StartFailure(this.error, this.exitCode);
  final RpcException error;
  final int exitCode;
}

/// The execution host: it takes the profile lock, opens the store, answers
/// `hello`, reconciles, serves the cleanup API, and ends its units when the
/// desktop goes (design D4, D5, D10).
class Host {
  Host({required this.profile, this.extension})
    : options = extension?.options ?? const HostOptions();

  final Directory profile;
  final HostExtension? extension;
  final HostOptions options;
  late final HostFaults faults = HostFaults(options.initialFaults);

  final Completer<int> _exit = Completer();
  late final Connection _connection;
  late final Future<_StartFailure?> _startup;

  ProfileLock? _lock;
  Store? _store;
  HostLog? _log;
  Ledger? _ledger;
  UnitManager? _units;
  CleanupService? _cleanup;
  WorkspaceService? _workspaces;
  WorkbenchService? _workbench;
  ProfileService? _profiles;
  RuntimeProfileService? _runtimeProfiles;
  TerminalService? _terminals;
  AgentService? _agents;
  ToolService? _tools;
  ToolEndpoint? _toolEndpoint;
  bool _stopping = false;

  /// The desktop sent `app/quit`: a close of its input is a quit (design D1).
  bool _quitAnnounced = false;

  /// How the instance before this one ended, read once under the profile lock
  /// before this instance is recorded and before reconciliation starts, which
  /// deletes unit-less earlier instance rows (design D5). Immutable.
  PreviousExitResult _previousExit = const PreviousExitResult(
    kind: PreviousExitKind.none,
  );

  /// Runs until the desktop goes away; returns the exit code.
  Future<int> run() {
    _startup = _start();
    _connection = Connection(
      input: stdin,
      // Non-blocking: a desktop that stops reading must not block the isolate
      // in a write, or the host could neither notice nor shut down.
      output: IOSinkAdapter(stdout.nonBlocking),
      capabilities: {
        Capability.workbench,
        Capability.projectFrame,
        Capability.terminal,
        Capability.agent,
        Capability.codex,
        Capability.codexSessionSettings,
        Capability.omp,
        Capability.ompHistory,
        Capability.agentExtensionsV1,
        Capability.agentTranscriptV1,
        if (options.advertiseAgentStreamOrder) Capability.agentStreamOrder,
        if (options.advertiseLifecycle) Capability.lifecycle,
        ...?extension?.capabilities,
      },
      onHello: _onHello,
      onRequest: _onRequest,
    );
    unawaited(_connection.closed.then(_onClosed));
    return _exit.future;
  }

  /// The lock, then the store, in that order; nothing is written to the
  /// profile before the lock is held (design D4, D12).
  Future<_StartFailure?> _start() async {
    try {
      if (!profile.existsSync()) profile.createSync(recursive: true);
    } on FileSystemException catch (e) {
      return _unavailable(e);
    }
    // The store holds profile environments, which can carry secrets: only
    // the owner may enter the profile (the files in it then need no mode of
    // their own), so a profile that cannot be made so is not used.
    if (!Platform.isWindows) {
      final refused = _notOwnerOnly();
      if (refused != null) return _unavailable(FileSystemException(refused));
    }
    try {
      _lock = await ProfileLock.tryAcquire(profile);
    } on FileSystemException catch (e) {
      return _unavailable(e);
    }
    if (_lock == null) {
      return _StartFailure(
        RpcException(
          ErrorCode.profileLocked,
          'Kumiko is already running: the profile ${profile.path} is in use',
          {'path': profile.path},
        ),
        HostExit.ok,
      );
    }
    final log = _log = HostLog.open(profile, version: hostVersion);
    try {
      _store = Store.open(profile, _lock!);
    } on StoreError catch (e) {
      log.event('store-failed', code: e.code);
      return _StartFailure(_storeError(e), HostExit.startFailed);
    }
    // An unreadable row is logged and reported as no previous instance: the
    // notice is a courtesy and must not block the start.
    try {
      _previousExit = Ledger.readPreviousExit(_store!);
    } on Object catch (e) {
      log.event('previous-exit-unreadable', code: '${e.runtimeType}');
    }
    log.event('host-start', ids: {'pid': pid});
    // The lock is held, so a socket file here is stale. A failure leaves the
    // host running without tools (design D7).
    final tools = _tools = ToolService(
      log: (message) => log.event('tool-service', code: message),
    );
    _toolEndpoint = await ToolEndpoint.start(
      service: tools,
      profile: profile,
      fault: options.toolEndpointFault,
      log: (op, detail) => log.event(op, code: detail),
    );
    return null;
  }

  /// Why the POSIX profile directory is not owner-only, or null when it is
  /// now: it is not a symbolic link, chmod to 0700 succeeded (only the owner
  /// or root may chmod), its mode reads back as 0700, and every entry in it
  /// is no symbolic link and could be made owner-only too.
  String? _notOwnerOnly() {
    if (FileSystemEntity.isLinkSync(profile.path)) {
      return 'it is a symbolic link';
    }
    if (!chmodPath(profile.path, 0x1c0)) {
      return 'it cannot be made owner-only (another account owns it?)';
    }
    if (FileStat.statSync(profile.path).mode & 0x1ff != 0x1c0) {
      return 'its mode does not stay owner-only (0700)';
    }
    // What was put there while it was open to others: no link, and nothing
    // another account owns. Now that it is 0700, nothing new can appear.
    for (final entry in profile.listSync(recursive: true, followLinks: false)) {
      if (entry is Link) return '${entry.path} is a symbolic link';
      if (!chmodPath(entry.path, entry is Directory ? 0x1c0 : 0x180)) {
        return '${entry.path} cannot be made owner-only';
      }
    }
    return null;
  }

  _StartFailure _unavailable(FileSystemException e) => _StartFailure(
    RpcException(
      ErrorCode.profileUnavailable,
      'the profile directory ${profile.path} cannot be used: ${e.message}',
      {'path': profile.path},
    ),
    HostExit.startFailed,
  );

  RpcException _storeError(StoreError e) => switch (e) {
    StoreMigrationFailed() => RpcException(
      ErrorCode.storeMigrationFailed,
      'store migration ${e.fromVersion} -> ${e.toVersion} failed in '
      '$_storePath: ${e.cause}',
      {
        'path': _storePath,
        'fromVersion': e.fromVersion,
        'toVersion': e.toVersion,
        'cause': '${e.cause}',
      },
    ),
    StoreNewer() => RpcException(
      ErrorCode.storeNewer,
      'the store $_storePath has version ${e.storeVersion}; this Kumiko '
      'supports up to ${e.supportedVersion}',
      {
        'path': _storePath,
        'storeVersion': e.storeVersion,
        'supportedVersion': e.supportedVersion,
      },
    ),
    StoreUnreadable() => RpcException(
      ErrorCode.storeUnreadable,
      'the store $_storePath cannot be opened as a database',
      {'path': _storePath, if (e.cause != null) 'cause': '${e.cause}'},
    ),
  };

  String get _storePath => '${profile.path}${Platform.pathSeparator}kumiko.db';

  Future<HelloInfo> _onHello(HelloParams params, Negotiated negotiated) async {
    final failure = await _startup;
    if (failure != null) {
      // Send the error, then exit: nothing else is served.
      unawaited(
        Future<void>(() async {
          await _connection.drain();
          await _finish(failure.exitCode);
        }),
      );
      throw failure.error;
    }

    final store = _store!;
    final log = _log!;
    final ledger = _ledger = Ledger(store);
    final instance = ledger.openInstance(
      hostPid: pid,
      hostStartedAt: processStartTime(pid),
      desktopPid: params.desktopPid,
      desktopStartedAt: params.desktopStartTime,
      os: Platform.operatingSystem,
    );
    final settler = Settler(
      ledger: ledger,
      log: log,
      faults: faults,
      killWait: options.killWait,
      fixtureScanTable: options.fixtureScanTable,
    );
    final resolver = WorkspaceResolver(
      faults: faults,
      timeout: options.resolveTimeout,
    );
    final units = _units =
        UnitManager(
            ledger: ledger,
            log: log,
            faults: faults,
            settler: settler,
            options: options,
            resolver: resolver,
          )
          ..desktop = DesktopInfo(
            pid: params.desktopPid,
            startTime: params.desktopStartTime,
            outerJobHeld: params.outerJobHeld ?? false,
          );
    if (Platform.isWindows) {
      final privateTemp = units.codexTemp = CodexPrivateTemp(units, profile);
      ledger.onUnitRemoved = privateTemp.rowRemoved;
    }
    final workspaces = _workspaces = WorkspaceService(
      store: store,
      ledger: ledger,
      log: log,
      options: options,
      resolver: resolver,
      notify: _connection.notify,
    );
    final profiles = _profiles = ProfileService(
      store: store,
      log: log,
      faults: faults,
      options: options,
    );
    _runtimeProfiles = RuntimeProfileService(
      store: store,
      log: log,
      faults: faults,
      options: options,
    );
    final terminals = _terminals = TerminalService(
      connection: _connection,
      units: units,
      profiles: profiles,
      workspaces: workspaces,
      faults: faults,
      options: options,
      log: log,
    );
    final drafts = DraftStore(
      file: File('${profile.path}${Platform.pathSeparator}drafts.sqlite'),
      faults: faults,
      deadline: options.draftDeadline,
      holdOpen: options.draftOpenHeld,
      log: (op, {code}) => log.event(op, code: code),
    );
    faults.onDraftRelease = drafts.releaseHeld;
    final agents = _agents = AgentService(
      profileDirectory: profile,
      connection: ConnectionOutbound(_connection),
      units: units,
      workspaces: workspaces,
      profiles: _runtimeProfiles!,
      store: store,
      options: options,
      qualifiedAdaptersOverride: extension?.qualifiedAdaptersOverride,
      tools: _tools!,
      drafts: drafts,
      toolDeliveryFailuresOverride: extension?.toolDeliveryFailuresOverride,
    );
    _workbench = WorkbenchService(
      store: store,
      ledger: ledger,
      workspaces: workspaces,
      faults: faults,
      inUse: (id) => terminals.usesWorkspace(id) || agents.usesWorkspace(id),
    );
    final cleanup = _cleanup = CleanupService(
      ledger: ledger,
      log: log,
      settler: settler,
      units: units,
      options: options,
      notify: _connection.notify,
      workspaceTarget: workspaces.cleanupTarget,
    )..startReconciliation(params.priorHost);
    // After reconciliation has started: the open of the draft file must not
    // delay it.
    drafts.start();
    units.onUnresolved = cleanup.sendState;
    log.event(
      'hello',
      ids: {'instance': instance, 'version': negotiated.version},
    );
    return HelloInfo(
      instanceId: '$instance',
      hostVersion: hostVersion,
      state: HostState.reconciling,
    );
  }

  static const _notAgentMethod = Object();

  /// The agent requests, with [params] as the host's native ids;
  /// [_notAgentMethod] for any other method.
  Future<Object?> _onAgentRequest(String method, Json params) async {
    switch (method) {
      case Method.agentStart:
        if (params['workspaceId'] == null || params['workspaceId'] == '') {
          throw RpcException(
            ErrorCode.workspaceRequired,
            'an agent needs a workspace',
          );
        }
        return (await _agents!.start(AgentStartParams.fromJson(params)))
            .toJson();
      case Method.agentContinue:
        return (await _agents!.continueSession(
          AgentContinueParams.fromJson(params),
        )).toJson();
      case Method.agentChildHistory:
        return (await _agents!.childHistory(
          AgentChildHistoryParams.fromJson(params),
        )).toJson();
      case Method.agentRecords:
        return (await _agents!.records(AgentRecordsParams.fromJson(params)))
            .toJson();
      case Method.agentAttach:
        _agents!.attach(AgentSessionParams.fromJson(params));
        return <String, Object?>{};
      case Method.agentPrompt:
        await _agents!.prompt(AgentPromptParams.fromJson(params));
        return <String, Object?>{};
      case Method.agentSteer:
        // Bounded on the desktop's form before its ids were restored.
        await _agents!.steer(AgentSteerParams.fromJson(params, bounded: false));
        return <String, Object?>{};
      case Method.agentQuestionAnswer:
        _agents!.questionAnswer(
          AgentQuestionAnswerParams.fromJson(params, bounded: false),
        );
        return <String, Object?>{};
      case Method.agentDraftSave:
        return (await _agents!.draftSave(AgentDraftSaveParams.fromJson(params)))
            .toJson();
      case Method.agentDraftLoad:
        return (await _agents!.draftLoad(AgentSessionParams.fromJson(params)))
            .toJson();
      case Method.agentDraftReset:
        EmptyParams.fromJson(params);
        await _agents!.draftReset();
        return <String, Object?>{};
      case Method.agentStop:
        _agents!.stop(AgentSessionParams.fromJson(params));
        return <String, Object?>{};
      case Method.agentPermissionReply:
        _agents!.permissionReply(AgentPermissionReplyParams.fromJson(params));
        return <String, Object?>{};
      case Method.agentClose:
        _agents!.close(AgentSessionParams.fromJson(params));
        return <String, Object?>{};
      case Method.agentRelease:
        _agents!.release(AgentSessionParams.fromJson(params));
        return <String, Object?>{};
    }
    return _notAgentMethod;
  }

  Future<Object?> _onRequest(String method, Json params) async {
    final cleanup = _cleanup!;
    switch (method) {
      case Method.appQuit:
        EmptyParams.fromJson(params);
        _quitAnnounced = true;
        return <String, Object?>{};
      case Method.appPreviousExit:
        EmptyParams.fromJson(params);
        return _previousExit.toJson();
    }
    switch (method) {
      case Method.cleanupList:
        return cleanup.list(CleanupListParams.fromJson(params)).toJson();
      case Method.cleanupUnits:
        return cleanup.unitsOf(CleanupUnitsParams.fromJson(params)).toJson();
      case Method.cleanupRetry:
        final p = CleanupActionParams.fromJson(params);
        return (await cleanup.retry(p.workspace)).toJson();
      case Method.cleanupConfirm:
        final p = CleanupActionParams.fromJson(params);
        return cleanup.confirm(p.workspace).toJson();
    }
    switch (method) {
      case Method.workbenchSave:
        final p = WorkbenchSaveParams.fromJson(params);
        return (await _workbench!.save(p)).toJson();
      case Method.workbenchLoad:
        return _workbench!.load().toJson();
      case Method.projectPreferences:
        final p = ProjectPreferencesParams.fromJson(params);
        return _workbench!.preferences(p.revision).toJson();
      case Method.workspaceList:
        return _workspaces!.list().toJson();
      case Method.workspaceOpen:
        final p = WorkspaceOpenParams.fromJson(params);
        return (await _workspaces!.open(p.path)).toJson();
      case Method.projectCheck:
        final p = ProjectCheckParams.fromJson(params);
        return (await _workspaces!.check(p.id)).toJson();
      case Method.projectList:
        final p = ProjectListParams.fromJson(params);
        return _workspaces!.listProject(p).toJson();
      case Method.projectOpen:
        final p = ProjectOpenParams.fromJson(params);
        return (await _workspaces!.openProject(p)).toJson();
      case Method.projectPreview:
        final p = ProjectPreviewParams.fromJson(params);
        return (await _workspaces!.previewProject(p)).toJson();
      case Method.projectCreate:
        final p = ProjectCreateParams.fromJson(params);
        return (await _workspaces!.createProject(p)).toJson();
      case Method.projectForget:
        final p = ProjectForgetParams.fromJson(params);
        return _workbench!.forgetProject(p).toJson();
    }
    switch (method) {
      case Method.profileList:
        return (await _profiles!.list()).toJson();
      case Method.profileSave:
        final p = ProfileSaveParams.fromJson(params);
        return (await _profiles!.save(p)).toJson();
      case Method.profileRemove:
        await _profiles!.remove(ProfileRemoveParams.fromJson(params));
        return <String, Object?>{};
      case Method.profileSetDefault:
        await _profiles!.setDefault(ProfileSetDefaultParams.fromJson(params));
        return <String, Object?>{};
    }
    final codexSettings = _connection.negotiated!.capabilities.contains(
      Capability.codexSessionSettings,
    );
    switch (method) {
      case Method.runtimeList:
        EmptyParams.fromJson(params);
        return (await _runtimeProfiles!.list(codexSettings: codexSettings))
            .toJson();
      case Method.runtimeSave:
        return (await _runtimeProfiles!.save(
          RuntimeSaveParams.fromJson(params),
          codexSettings: codexSettings,
        )).toJson();
      case Method.runtimeRemove:
        return (await _runtimeProfiles!.remove(
          RuntimeRemoveParams.fromJson(params),
          codexSettings: codexSettings,
        )).toJson();
      case Method.runtimeSetDefault:
        return (await _runtimeProfiles!.setDefault(
          RuntimeSetDefaultParams.fromJson(params),
          codexSettings: codexSettings,
        )).toJson();
      case Method.runtimeReset:
        return (await _runtimeProfiles!.reset(
          RuntimeResetParams.fromJson(params),
          codexSettings: codexSettings,
        )).toJson();
      case Method.runtimeSetLevel:
        return (await _runtimeProfiles!.setLevel(
          RuntimeSetLevelParams.fromJson(params),
          codexSettings: codexSettings,
        )).toJson();
    }
    switch (method) {
      case Method.terminalOpen:
        final p = TerminalOpenParams.fromJson(params);
        return (await _terminals!.open(p)).toJson();
      case Method.terminalAttach:
        await _terminals!.attach(TerminalAttachParams.fromJson(params));
        return <String, Object?>{};
      case Method.terminalResize:
        _terminals!.resize(TerminalResizeParams.fromJson(params));
        return <String, Object?>{};
      case Method.terminalClose:
        _terminals!.close(TerminalCloseParams.fromJson(params));
        return <String, Object?>{};
      case Method.terminalRelease:
        _terminals!.release(TerminalReleaseParams.fromJson(params));
        return <String, Object?>{};
      case Method.terminalActivity:
        final p = TerminalActivityParams.fromJson(params);
        return (await _terminals!.activity(p)).toJson();
    }
    final agents = _agents;
    if (agents != null && method.startsWith('agent/')) {
      // Every agent request and result crosses its run's desktop id
      // mapping; a start names its run only in its result.
      final inbound = agents.idsFor(params['sessionId']);
      // A bounded control is checked as the desktop sent it: a restored
      // native id can be longer than its stand-in, and an answer the desktop
      // validated must still reach the runtime.
      switch (method) {
        case Method.agentSteer:
          AgentSteerParams.fromJson(params);
        case Method.agentQuestionAnswer:
          AgentQuestionAnswerParams.fromJson(params);
      }
      final result = await _onAgentRequest(method, inbound.fromDesktop(params));
      if (!identical(result, _notAgentMethod)) {
        final run = result is Json ? result['sessionId'] : null;
        return (run == null ? inbound : agents.idsFor(run)).json(result);
      }
    }
    if (method.startsWith('test/') && extension != null) {
      return extension!.handle(
        HostServices(
          units: _units!,
          faults: faults,
          connection: _connection,
          agents: _agents!,
          tools: _tools!,
          terminals: _terminals!,
        ),
        method,
        params,
      );
    }
    throw RpcException(ErrorCode.methodNotAvailable, method);
  }

  /// The connection ended: the desktop quit, died, broke the contract, or
  /// stopped reading. End every unit within the deadline and exit.
  Future<void> _onClosed(CloseReason reason) async {
    final code = switch (reason.kind) {
      CloseReason.protocolViolation => HostExit.protocolViolation,
      CloseReason.controlOverflow => HostExit.controlOverflow,
      CloseReason.inputClosed => HostExit.ok,
      _ => HostExit.connectionFailed,
    };
    if (code != HostExit.ok) {
      stderr.writeln('kumiko_host: connection closed: $reason');
    }
    await _startup;
    if (_stopping) return;
    final units = _units;
    final quit = _quitAnnounced && reason.kind == CloseReason.inputClosed;
    final clock = Stopwatch()..start();
    Duration remaining() => options.shutdownDeadline - clock.elapsed;
    if (units != null) units.shuttingDown = true;
    // Git owns a working-directory handle until its process exits. Drain
    // admitted checks alongside session shutdown within the same budget.
    final checks = _workspaces?.shutdown();
    // Leave the rest of the shared deadline to containment. Do not give a
    // short configured shutdown budget entirely to the native phase.
    final half = remaining() ~/ 2;
    const nativeGrace = Duration(seconds: 4);
    final graceful = quit
        ? _agents?.gracefulOmpQuit(half < nativeGrace ? half : nativeGrace)
        : null;
    // No new tool connection once the desktop is gone; the socket file goes.
    await _toolEndpoint?.close();
    _terminals?.dispose();
    await graceful;
    _agents?.dispose();
    if (units != null) {
      _log?.event('shutdown', code: reason.kind);
      await _cleanup?.reconciliation?.timeout(remaining(), onTimeout: () {});
      await units.shutdown(remaining());
      await _agents?.finishShutdown();
    }
    await checks?.timeout(remaining(), onTimeout: () {});
    // A quit needs both: the desktop said so, and then closed its input. Any
    // other end (broken pipe, violation, overflow) is not recorded as one.
    await _finish(code, quit: quit);
  }

  Future<void> _finish(int code, {bool quit = false}) async {
    if (_stopping) return;
    _stopping = true;
    final units = _units;
    try {
      _ledger?.closeInstance(
        cleanly: units != null && units.live.isEmpty,
        quit: quit,
      );
    } on Object {
      // The row stays as it is; the next host reconciles.
    }
    _log?.event('host-exit', code: '$code');
    try {
      await _toolEndpoint?.close();
    } on Object {
      // Best effort; the profile lock replaces a stale socket.
    }
    try {
      _store?.close();
      await _lock?.release();
    } on Object {
      // The OS releases the lock when the process ends.
    }
    if (!_exit.isCompleted) _exit.complete(code);
  }
}
