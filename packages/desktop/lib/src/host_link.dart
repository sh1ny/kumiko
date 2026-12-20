import 'dart:typed_data';

import 'package:host_protocol/host_protocol.dart';

/// What the desktop UI needs from a started host. The real one wraps a
/// [HostSession] (`launcher_link.dart`); widget tests script a fake, so no UI
/// test starts a process.
abstract interface class HostLink {
  /// The host's answer to `hello`.
  HelloResult get hello;

  /// Completes when the host exits, its connection ends, or it breaks the
  /// protocol. Never completes after [quit].
  Future<HostLoss> get lost;

  /// The `cleanup/state` notifications (design D5). Each listener first
  /// receives the newest state already seen, if any.
  Stream<CleanupState> get cleanupStates;

  /// `cleanup/list`. [revision] is the one the caller last saw; [workspace]
  /// (a workspace `id`) limits the list to that workspace.
  Future<CleanupListResult> cleanupList({
    String? cursor,
    int? revision,
    String? workspace,
  });

  /// `cleanup/units`: one page of every unit of [workspace] (a
  /// `target_identity`), from the start or after [cursor].
  Future<CleanupUnitsResult> cleanupUnits(
    String workspace, {
    String? cursor,
    int? revision,
  });

  /// `cleanup/retry`, for every unit of [workspace] (a `target_identity`).
  Future<CleanupActionResult> cleanupRetry(String workspace);

  /// `cleanup/confirm`, for every unit of [workspace].
  Future<CleanupActionResult> cleanupConfirm(String workspace);

  /// The `workspace/changed` notifications.
  Stream<WorkspaceChanged> get workspaceChanges;

  /// `workbench/load`: the stored surfaces, those that could not be read, the
  /// upgrade notice, the workspaces and the cleanup revision.
  Future<WorkbenchLoadResult> workbenchLoad();

  /// `project/preferences` for the same revision as [workbenchLoad].
  Future<ProjectPreferencesResult> projectPreferences(int revision);

  /// `workbench/save` of the whole [workbench]. The host stores it only when
  /// [revision] is above its stored one; otherwise it fails with
  /// `stale-revision` ([storedRevisionOf]). [dismissNotice] clears the
  /// upgrade notice.
  Future<WorkbenchSaveResult> workbenchSave(
    Json workbench,
    int revision, {
    List<String> hiddenPanels = const [],
    bool dismissNotice = false,
    PanelWidths? panelWidths,
  });

  /// `workspace/open`: registers the folder at [path] (or finds it).
  Future<WorkspaceOpenResult> workspaceOpen(String path);

  /// `project/check`: re-checks the directory and repository of [id].
  Future<ProjectCheckResult> projectCheck(String id);

  /// One read-only page of a checked repository's worktrees or local bases.
  Future<ProjectListResult> projectList(ProjectListParams params);

  /// Verify and save a listed checkout, or return its existing saved ID.
  Future<ProjectOpenResult> projectOpen(ProjectOpenParams params);

  Future<ProjectPreviewResult> projectPreview(ProjectPreviewParams params);

  Future<ProjectCreateResult> projectCreate(ProjectCreateParams params);

  /// `workspace/list`.
  Future<WorkspaceListResult> workspaceList();

  /// `project/forget`: forgets exactly the confirmed, saved members.
  Future<ProjectForgetResult> projectForget(ProjectForgetParams params);

  /// `profile/list` (capability `terminal`).
  Future<ProfileListResult> profileList();

  /// `profile/save` (capability `terminal`): creates or replaces a
  /// user-defined profile and returns it as stored.
  Future<ShellProfile> saveProfile(ShellProfile profile);

  /// `profile/remove` (capability `terminal`): forgets a user profile.
  Future<void> removeProfile(String id);

  /// `profile/setDefault` (capability `terminal`).
  Future<void> setDefaultProfile(String id);

  /// `terminal/open`, then the attach handshake (design D4): both channels
  /// are registered, `terminal/attach` is sent, and only then is the output
  /// window granted. Pausing the returned output stream stops credit, so the
  /// host stops reading the terminal.
  Future<TerminalChannels> openTerminal(TerminalOpenParams params);

  /// `terminal/resize`.
  Future<void> resizeTerminal(String terminalId, int cols, int rows);

  /// `terminal/close`.
  Future<void> closeTerminal(String terminalId);

  /// `terminal/activity`: what each of at most 64 terminals runs now. The
  /// host refuses a concurrent request (`busy`).
  Future<TerminalActivityResult> terminalActivity(List<String> terminalIds);

  /// `terminal/release`: closes an ended terminal's channels.
  Future<void> releaseTerminal(String terminalId);

  /// The `terminal/exited` notifications.
  Stream<TerminalExited> get terminalExits;

  /// The `terminal/closeFailed` notifications.
  Stream<TerminalCloseFailed> get terminalCloseFailures;

  Future<RuntimeListResult> runtimeList();
  Future<RuntimeListResult> saveRuntimeProfile(
    RuntimeProfile profile, {
    bool makeDefault = false,
  });
  Future<RuntimeListResult> removeRuntimeProfile(String id);
  Future<RuntimeListResult> setDefaultRuntimeProfile(
    String id,
    String runtimeKind,
  );
  Future<RuntimeListResult> resetRuntimeProfile(String id);
  Future<RuntimeListResult> setAgentsPermissionLevel(PermissionLevel level);

  Future<AgentStartResult> startAgent(AgentStartParams params);
  Future<AgentContinueResult> continueAgent(
    String sessionId, {
    String? runtimeProfileId,
  });

  /// Registers the bounded decoder before attach, then grants channel credit.
  /// A single synchronous consumer owns this stream; cancelling releases the
  /// local channel. The host's session channel is freed with [releaseAgent].
  Stream<AgentEvent> attachAgent(
    String sessionId,
    int eventChannel, {
    bool omp = false,
  });
  Future<AgentChildHistoryResult> agentChildHistory(
    AgentChildHistoryParams params,
  );
  Future<void> promptAgent(AgentPromptParams params);
  Future<void> steerAgent(AgentSteerParams params);
  Future<void> answerAgentQuestion(AgentQuestionAnswerParams params);
  Stream<AgentQuestionRequestedParams> get agentQuestions;
  Stream<AgentQuestionResolvedParams> get agentQuestionResolutions;
  Future<void> stopAgent(String sessionId);
  Future<void> replyAgentPermission(AgentPermissionReplyParams params);
  Future<void> closeAgent(String sessionId);
  Future<void> releaseAgent(String sessionId);
  Future<AgentRecordsResult> agentRecords(List<String> sessionIds);

  /// `agent/draftSave`: stores one session's composer text at one revision.
  /// The host refuses a revision not above the stored one with
  /// `stale-revision` ([storedRevisionOf]).
  Future<AgentDraftSaveResult> draftSave(AgentDraftSaveParams params);

  /// `agent/draftLoad`: the stored text (if any) and the stored revision.
  Future<AgentDraftLoadResult> draftLoad(String sessionId);

  /// `agent/draftReset`: discards the draft store. The host refuses it
  /// (`draft-store-in-use`) unless drafts are disabled.
  Future<void> draftReset();

  /// The `agent/draftStoreReady` notifications: the draft store became
  /// available (after a slow open, a stall, or a reset).
  Stream<void> get draftStoreReady;

  Stream<AgentStateParams> get agentStates;
  Stream<AgentPermissionRequestedParams> get agentPermissionRequests;
  Stream<AgentPermissionResolvedParams> get agentPermissionResolutions;
  Stream<AgentStopResultParams> get agentStopResults;
  Stream<AgentTurnEndedParams> get agentTurnEnds;
  Stream<AgentExitedParams> get agentExits;
  Stream<AgentCloseFailedParams> get agentCloseFailures;

  /// `app/previousExit` (capability `lifecycle`): how the instance before
  /// this host's ended, as the host captured it before reconciliation.
  Future<PreviousExitResult> previousExit();

  /// `app/quit` (capability `lifecycle`): tells the host that the connection
  /// close which follows is a quit.
  Future<void> announceQuit();

  /// Ends the host as the desktop quits.
  Future<void> quit();
}

/// An attached terminal's two data channels.
class TerminalChannels {
  TerminalChannels({
    required this.terminalId,
    required this.output,
    required this.write,
  });

  final String terminalId;

  /// The terminal's output, in order. Single subscription.
  final Stream<Uint8List> output;

  /// Sends input; completes once the bytes are within the input window.
  final Future<void> Function(Uint8List bytes) write;
}

/// Starts a host. Throws [HostStartException]; Restart host calls it again.
typedef HostConnector = Future<HostLink> Function();

const workbenchCapabilities = {Capability.workbench, Capability.projectFrame};

/// All desktop entry points require the same workbench, even the spike.
Future<HostLink> connectWorkbench(HostConnector connector) async {
  final link = await connector();
  final hello = link.hello;
  String? failure;
  if (!protocolVersions.contains(hello.version)) {
    failure = 'host protocol ${hello.version} is outside $protocolVersions';
  } else {
    for (final capability in workbenchCapabilities) {
      if (!hello.capabilities.contains(capability)) {
        failure = 'the host does not offer the $capability capability';
        break;
      }
    }
  }
  if (failure == null) return link;
  await link.quit();
  throw HostStartException(
    HostStartFailure.helloRejected,
    failure,
    reason: ErrorCode.incompatibleVersion,
  );
}
