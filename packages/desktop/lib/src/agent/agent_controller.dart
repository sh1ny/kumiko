import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math';

import 'package:domain/domain.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:host_protocol/host_protocol.dart';

import '../host_link.dart';
import '../view_closer.dart';
import 'agent_fold_state.dart';
import 'agent_transcript.dart';
import 'codex_session_status.dart';
import 'agent_text_ingress.dart';
import 'draft_saver.dart';
import 'omp_child_view.dart';

export 'agent_fold_state.dart';
export 'agent_transcript.dart';

const agentChatKind = 'agent-chat';
const agentCloseWarning = 'Are you sure you want to stop the running agent?';
const agentAuthGuidance =
    'Claude Code is not signed in. Run claude in a terminal and sign in natively, then Retry.';

bool _nativePeer(HostLink? host) =>
    host != null &&
    const [
      Capability.agent,
      Capability.codex,
      Capability.agentExtensionsV1,
    ].every(host.hello.capabilities.contains);

bool _ompHistoryPeer(HostLink? host) =>
    host?.hello.capabilities.contains(Capability.ompHistory) == true;

class NativeQuestion {
  NativeQuestion(this.request);
  final AgentQuestionRequestedParams request;
  bool replying = false;
  String? unavailable;
}

enum AgentLinkPhase { pending, live, closing, ended }

/// A chat's part in its folder's status on the sidebar (S3), most urgent
/// first: a folder shows the first of its chats' statuses in this order.
enum FolderAgentStatus {
  approval('Waiting for approval'),
  failed('Failed'),
  stoppedOrUnknown('Stopped or unknown'),
  working('Running'),
  delegated('Delegated work running'),
  ompMayBeWorking('OMP may still be working');

  const FolderAgentStatus(this.label);

  final String label;
}

class AgentLink extends ChangeNotifier {
  AgentLink({
    required this.paneId,
    required this.workspaceId,
    required this.runtimeName,
    required DraftQueue draftQueue,
    required DraftSend draftSend,
    required void Function() onDraftChanged,
    this.sessionId,
  }) {
    draft = DraftSaver(
      text: () => _disposed ? _finalText : prompt.text,
      send: draftSend,
      queue: draftQueue,
      onChange: onDraftChanged,
    );
    _lastText = prompt.text;
    prompt.addListener(_promptChanged);
    folds.watch(transcript);
  }
  final String paneId;
  final String workspaceId;
  String runtimeName;
  String runtimeKind = 'claude-code';
  bool _nativeControlsNegotiated = false;
  bool _ompHistoryNegotiated = false;
  String? _continueUnavailable;
  String? _historyUnconfirmed;

  /// Why this pane does not run its saved session: the record names another
  /// workspace, or none (D11). Such a pane keeps the record and shows
  /// [savedPath] with this reason; it has no composer, binds no draft and
  /// offers no Continue. Worked out again on every restore.
  String? mismatch;

  /// The folder the saved session ran in, as its record gives it.
  String? savedPath;

  /// A restored pane whose session record has not answered yet: its folder
  /// is not known to match, so it takes no text and offers no Continue
  /// until the record arrives (D11). A failed read leaves it set.
  bool awaitingRecord = false;

  /// This pane's session is known to belong to its folder: it was started
  /// here, or its record said so. A session's folder never changes, so a
  /// restarted host's record check does not take its composer away.
  bool folderConfirmed = false;
  String? get continueUnavailable => runtimeKind != 'omp'
      ? null
      : !_ompHistoryNegotiated
      ? 'OMP Continue requires an omp-history connection.'
      : switch (_continueUnavailable) {
          null => null,
          'omp-locator-unavailable' =>
            'The saved OMP native session file is unavailable.',
          _ => 'This OMP conversation cannot be continued.',
        };
  String? get historyWarning => switch (_historyUnconfirmed) {
    null => null,
    'noNativePersistence' =>
      'OMP history is unavailable: this run did not use a native session file.',
    'nativeExitNonzero' =>
      'OMP history save was not confirmed: OMP exited with an error.',
    'nativeTransportFailed' =>
      'OMP history save was not confirmed: communication with OMP failed.',
    'storeWriteFailed' =>
      'Kumiko could not record whether OMP saved its history.',
    _ => 'OMP history save was not confirmed before cleanup.',
  };
  String? runId;

  /// Counts the runs this link began after its first: Continue starts a new
  /// run in the same link (a close compares it, see [ViewCloser]).
  int runs = 0;
  String? turnId;
  final Map<String, AgentEvent> _ompChildren = {};
  Iterable<AgentEvent> get ompChildren => _ompChildren.values;
  int nativeSeq = -1;
  bool steering = false;
  String? steeringUnavailable;
  String? permissionReplyUnavailable;
  final Map<String, NativeQuestion> questions = {};
  bool get canSteer =>
      runtimeKind == 'codex' &&
      _nativeControlsNegotiated &&
      capabilities.contains('steer') &&
      connected &&
      phase == AgentLinkPhase.live &&
      state == AgentState.running &&
      runId != null &&
      turnId != null &&
      !steering &&
      !_promptAdmitting &&
      steeringUnavailable == null &&
      _settingsReceived &&
      !streamFailed;

  String get authGuidance => switch (runtimeKind) {
    'codex' => 'Codex is not signed in. Run codex in a terminal and sign in natively, then Retry.',
    'omp' => 'OMP sign-in and models are managed by OMP; run `omp` in a terminal to set them up',
    _ => agentAuthGuidance,
  };
  String? sessionId;
  String? runtimeProfileId;
  AgentAdapter? adapter;
  List<String> capabilities = const [];
  final AgentTranscript transcript = AgentTranscript();

  /// This chat's open and folded items: view state, never stored (D4).
  final AgentFoldState folds = AgentFoldState();
  final TextEditingController prompt = TextEditingController();
  final FocusNode promptFocus = FocusNode();
  final Map<String, AgentPermission> _pendingPermissions = {};
  // State can precede the request itself. A hint drives the approval icon,
  // never a numeric badge. Delegated totals describe these same requests.
  bool _waitingHint = false;
  bool get _acceptsRequests =>
      live &&
      !streamFailed &&
      state != AgentState.failed &&
      state != AgentState.ended;
  int get waitingCount => _pendingPermissions.length + questions.length;
  Iterable<AgentPermission> get permissions sync* {
    final retained = <String>{};
    for (final entry in transcript.entries) {
      final permission = entry.permission;
      if (permission == null) continue;
      retained.add(permission.request.requestId);
      yield permission;
    }
    for (final entry in _pendingPermissions.entries) {
      if (!retained.contains(entry.key)) yield entry.value;
    }
  }

  void _present() {
    if (!_disposed && !abandoned) notifyListeners();
  }

  bool _positionsNegotiated = false;
  int _lastPermissionPosition = 0;
  Queue<AgentPermission>? _deferredPermissions;
  int _deferredBytes = 0;
  String? transcriptOrderError;

  void _recordOrderError() {
    transcriptOrderError =
        'Transcript order could not be verified for an approval.';
  }

  void _placePermission(AgentPermission permission) {
    _ingress?.flush();
    final position = permission.request.afterEventCount;
    if (!_positionsNegotiated || transcriptOrderError != null) {
      transcript.addPermission(permission);
    } else if (position == null ||
        position < _lastPermissionPosition ||
        position < _receivedEvents ||
        (_exit != null && position > _exit!.eventCount)) {
      _recordOrderError();
      // The positions no longer describe one ordered stream. Keep approvals
      // in control-arrival order rather than deferring to a suspect watermark.
      _settleDeferredPermissions();
      transcript.addPermission(permission);
    } else {
      _lastPermissionPosition = position;
      if (position == _receivedEvents) {
        transcript.addPermission(permission);
      } else {
        permission.awaitingPosition = true;
        (_deferredPermissions ??= Queue()).add(permission);
        _deferredBytes += permission.transcriptBytes;
      }
    }
    _trimDeferredHistory();
  }

  void _advancePermissions() {
    final waiting = _deferredPermissions;
    if (waiting == null ||
        waiting.isEmpty ||
        waiting.first.request.afterEventCount! > _receivedEvents) {
      return;
    }
    _ingress?.flush();
    do {
      final permission = waiting.removeFirst();
      _deferredBytes -= permission.transcriptBytes;
      permission.awaitingPosition = false;
      transcript.addPermission(permission);
    } while (waiting.isNotEmpty &&
        waiting.first.request.afterEventCount! <= _receivedEvents);
    _trimDeferredHistory();
    _present();
  }

  void _trimDeferredHistory() {
    final waiting = _deferredPermissions;
    if (waiting == null || waiting.isEmpty) return;
    while (transcript.length + waiting.length > maxTranscriptEntries ||
        transcript.bytes + _deferredBytes > maxTranscriptBytes) {
      if (transcript.length != 0) {
        transcript.dropOldest();
      } else {
        final oldest = waiting.removeFirst();
        _deferredBytes -= oldest.transcriptBytes;
        oldest.awaitingPosition = false;
        // A still-active approval remains available through the pending map.
        transcript.hiddenEntries++;
      }
    }
  }

  void _settleDeferredPermissions() {
    final waiting = _deferredPermissions;
    if (waiting == null || waiting.isEmpty) return;
    while (waiting.isNotEmpty) {
      final permission = waiting.removeFirst();
      permission.awaitingPosition = false;
      transcript.addPermission(permission);
    }
    _deferredPermissions = null;
    _deferredBytes = 0;
  }

  void _finishTranscript() {
    _ingress?.flush();
    _ingress = null;
    if (_deferredPermissions?.isNotEmpty ?? false) {
      _recordOrderError();
      _settleDeferredPermissions();
      _present();
    }
  }

  Iterable<AgentPermission> get hiddenPendingPermissions {
    final retained = {
      for (final entry in transcript.entries)
        if (entry.permission != null) entry.permission!.request.requestId,
    };
    return _pendingPermissions.entries
        .where((e) => !retained.contains(e.key))
        .map((e) => e.value);
  }

  AgentLinkPhase phase = AgentLinkPhase.ended;
  AgentState state = AgentState.ended;
  AgentDelegated? delegated;
  bool get delegatedWork => delegated?.hasWork ?? false;
  String? get delegatedLabel {
    final activity = delegated;
    if (activity == null) return null;
    final uncertainty =
        runtimeKind == 'omp' && (activity.incomplete || activity.nativeWork)
        ? '; OMP may still be working'
        : activity.incomplete
        ? '; incomplete'
        : '';
    final count = activity.activeChildren;
    return 'Delegated activity: $count active child${count == 1 ? '' : 'ren'}, '
        '${activity.waitingRequests} waiting requests$uncertainty'
        '${activity.childVisibilityUnavailable ? '; subagent activity unavailable' : ''}';
  }

  /// The delegated summary of the pane header (design D14), from the same
  /// facts as [delegatedLabel], each part apart and whether it warns: the
  /// counts, then OMP's or another runtime's uncertainty, then unavailable
  /// subagent activity. Null without delegated state.
  List<(String, bool)>? get delegatedSummary {
    final activity = delegated;
    if (activity == null) return null;
    final flags = [
      if (runtimeKind == 'omp' && (activity.incomplete || activity.nativeWork))
        'OMP may still be working'
      else if (activity.incomplete)
        'incomplete',
      if (activity.childVisibilityUnavailable) 'subagent activity unavailable',
    ];
    final active = activity.activeChildren;
    final waiting = activity.waitingRequests;
    return [
      (
        active == 0 && waiting == 0 && flags.isEmpty
            ? 'No subagents'
            : '$active subagent${active == 1 ? '' : 's'} working · '
                  '$waiting waiting',
        false,
      ),
      for (final flag in flags) (flag, true),
    ];
  }

  /// Stores this session's composer text on the host (design D3).
  late final DraftSaver draft;
  int get draftRevision => draft.revision;

  /// Another pane already owns this session's composer: a session id has one
  /// link with a composer (design D3, one writer per session).
  bool composerHidden = false;

  /// The host's draft store is disabled (shown on every chat pane).
  bool draftStorageDisabled = false;

  /// Why the stored draft could not be read, until a save syncs the link.
  String? loadFailure;
  String? loadFailureCode;

  /// The close confirmation named an unsaved draft: confirming accepts it.
  bool draftWarned = false;
  String _lastText = '';
  bool _muted = false;
  bool _disposed = false;
  String _finalText = '';

  void _promptChanged() {
    final value = prompt.text;
    if (value == _lastText) return;
    _lastText = value;
    if (!_muted) draft.edit();
  }

  /// Sets the composer without counting an edit (a loaded or cleared draft).
  void _setComposer(String value) {
    _muted = true;
    try {
      prompt.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
      _lastText = value;
    } finally {
      _muted = false;
    }
  }

  /// Why the composer's text is not stored, for the pane and the close
  /// confirmation; null when it is stored, or there is nothing to lose.
  String? get unsavedReason {
    if (composerHidden) return null;
    // An emptied composer has nothing to lose, but a failed removal leaves
    // the old draft stored, and it comes back on reopen.
    if (prompt.text.isEmpty) return draft.dirty ? draft.failure : null;
    if (sessionId == null || !known) return 'session not saved yet';
    if (draftStorageDisabled) return 'draft storage unavailable';
    if (draft.failure != null && draft.dirty) return draft.failure;
    return null;
  }

  String? get draftNotice {
    if (composerHidden) return null;
    if (unsavedReason case final reason?) return 'Draft not saved: $reason';
    if (draftStorageDisabled && sessionId != null && known) {
      return 'Draft not saved: draft storage unavailable';
    }
    if (loadFailure != null && !draft.synced) {
      return 'Draft not loaded: $loadFailure';
    }
    return null;
  }

  /// Latest Kumiko tools status reported by the host for the live run, ordered
  /// with [seq]. Null until reported, and after host loss or a fresh restore.
  AgentTools? tools;
  String? get toolsLabel {
    final t = tools;
    if (t == null || hostLost || saved || phase == AgentLinkPhase.ended) {
      return null;
    }
    return switch (t.status) {
      AgentToolsStatus.notYetUsed => 'Kumiko tools: not yet used',
      AgentToolsStatus.connected => 'Kumiko tools: connected',
      AgentToolsStatus.notStarted => 'Kumiko tools: not started by the adapter',
      // The host sends a recorded adapter-version failure as
      // `for <adapter> <version>: <failure>` (spec: *Kumiko tools unavailable
      // for <adapter> <version>: <recorded failure>*), and an endpoint failure
      // as `endpoint-unavailable: <cause>`.
      AgentToolsStatus.unavailable => switch (t.reason) {
        null || '' => 'Kumiko tools unavailable',
        final r when r.startsWith('for ') => 'Kumiko tools unavailable $r',
        final r => 'Kumiko tools unavailable: $r',
      },
      AgentToolsStatus.unknown => null,
    };
  }

  int seq = -1;
  bool connected = false;
  bool known = false;
  bool saved = false;
  bool hostLost = false;
  bool closeRequested = false;

  /// **Stop** in the exit dialog closed this session: its pane stays, saved
  /// and not running (design D1).
  bool exitStop = false;

  /// The host could not confirm the unit ended (`agent/closeFailed`).
  String? closeFailure;
  bool abandoned = false;
  bool sending = false;
  bool _promptAdmitting = false;
  bool stopping = false;
  bool streamFailed = false;
  String? error;
  String? errorCode;
  String? _resumeReason;
  String? lastPrompt;
  String? _lastAcceptedPrompt;
  String? get lastAcceptedPrompt => _lastAcceptedPrompt;
  AgentStopResultParams? stopResult;
  StreamSubscription<AgentEvent>? _events;
  AgentTextIngress? _ingress;
  int _receivedEvents = 0;
  AgentExitedParams? _exit;
  Future<void>? _releasing;
  bool get _draining => _exit != null || _releasing != null;
  bool _settingsReceived = false;
  CodexSessionStatus? _codexStatus;
  CodexSessionStatus? get codexStatus => _codexStatus;
  bool applyingSettings = false;

  bool get waitingForSettings =>
      phase == AgentLinkPhase.pending ||
      (phase == AgentLinkPhase.live &&
          !streamFailed &&
          state != AgentState.failed &&
          (!_settingsReceived || state == AgentState.starting));

  bool get canSend =>
      connected &&
      phase == AgentLinkPhase.live &&
      state == AgentState.idle &&
      _settingsReceived &&
      !sending &&
      !_promptAdmitting &&
      !steering &&
      !streamFailed;
  bool get canStop =>
      connected &&
      phase == AgentLinkPhase.live &&
      !stopping &&
      (state == AgentState.running ||
          state == AgentState.waitingApproval ||
          delegatedWork);
  bool get canContinue =>
      connected &&
      known &&
      mismatch == null &&
      !awaitingRecord &&
      phase == AgentLinkPhase.ended &&
      !_draining &&
      continueUnavailable == null;
  // Native restoration retains resume-unavailable as the outer diagnostic.
  bool get requiresAuthentication =>
      errorCode == ErrorCode.authRequired ||
      (errorCode == ErrorCode.resumeUnavailable &&
          _resumeReason == ErrorCode.authRequired);
  bool get canRetry =>
      connected &&
      ((phase == AgentLinkPhase.ended &&
              state == AgentState.failed &&
              !_draining &&
              (!known || requiresAuthentication)) ||
          (phase == AgentLinkPhase.live &&
              state == AgentState.idle &&
              requiresAuthentication &&
              lastPrompt != null));
  bool get canNewSession =>
      connected && phase == AgentLinkPhase.ended && !_draining;
  bool get canStartAnyway =>
      canNewSession &&
      !known &&
      runtimeKind == 'claude-code' &&
      runtimeProfileId != null &&
      errorCode == ErrorCode.settingsUnqualified;

  bool get canChangeFailedProfile =>
      canNewSession &&
      error != null &&
      (!known || (runs == 0 && errorCode == ErrorCode.settingsNotApplied));
  bool get live =>
      phase == AgentLinkPhase.live || phase == AgentLinkPhase.closing;

  /// What this chat adds to its folder's status (S3); null when it is idle
  /// with no delegated work, saved, ended, or names another folder's
  /// session (D11).
  FolderAgentStatus? get folderStatus {
    if (mismatch != null) return null;
    if (hostLost) return FolderAgentStatus.stoppedOrUnknown;
    if (saved) return null;
    if (streamFailed || state == AgentState.failed) {
      return FolderAgentStatus.failed;
    }
    if (_waitingHint || waitingCount > 0) return FolderAgentStatus.approval;
    return workStatus;
  }

  /// A request can coexist with work in another thread of the same chat.
  FolderAgentStatus? get workStatus {
    if (phase == AgentLinkPhase.pending) return FolderAgentStatus.working;
    if (!live) return null;
    switch (state) {
      case AgentState.starting || AgentState.running || AgentState.stopping:
        return FolderAgentStatus.working;
      case _:
    }
    final activity = delegated;
    if (activity == null ||
        (activity.activeChildren == 0 &&
            !activity.incomplete &&
            !activity.nativeWork)) {
      return null;
    }
    if (activity.activeChildren > 0) return FolderAgentStatus.delegated;
    // The work cannot be ruled out, but none is seen running.
    return runtimeKind == 'omp'
        ? FolderAgentStatus.ompMayBeWorking
        : FolderAgentStatus.delegated;
  }

  String get statusLabel {
    if (hostLost) return 'Stopped or unknown';
    if (saved) return 'Saved, not running';
    if (streamFailed) return 'Failed';
    if (phase == AgentLinkPhase.pending) return 'Starting';
    return switch (state) {
      AgentState.starting => 'Starting',
      AgentState.idle => 'Idle',
      AgentState.running => 'Running',
      AgentState.waitingApproval => 'Waiting for approval',
      AgentState.stopping => 'Stopping',
      AgentState.closing => 'Closing',
      AgentState.ended => 'Ended',
      AgentState.failed => 'Failed',
    };
  }

  String? get stopLabel {
    final result = stopResult;
    if (result == null) return null;
    final label = switch (result.outcome) {
      AgentStopOutcome.stopped => 'Stopped',
      AgentStopOutcome.finishedFirst => 'Finished before Stop',
      AgentStopOutcome.endedWithError => 'Turn ended with an error after Stop',
      AgentStopOutcome.notConfirmed => 'Stop not confirmed',
      AgentStopOutcome.notRunning => 'No turn running',
    };
    return '$label${result.late ? ' (after the deadline)' : ''}';
  }

  @override
  void dispose() {
    if (_disposed) return;
    _finalText = prompt.text;
    _disposed = true;
    _ingress?.discard();
    prompt.removeListener(_promptChanged);
    prompt.dispose();
    promptFocus.dispose();
    transcript
      ..onDrop = null
      ..onReset = null;
    folds.dispose();
    super.dispose();
  }
}

/// Owns only desktop display state. Host state notifications are authoritative;
/// data events never change the turn state, including late trailing data.
typedef RuntimeSelection = ({RuntimeProfile profile, bool checked});

class AgentController extends ChangeNotifier implements ViewCloser {
  AgentController({
    required this.removePane,
    required this.savePaneState,
    required this.focusPane,
    this.splitOmpChild,
    this.canLaunch,
    this.reportMessage,
    this.startBatchTimer = Timer.new,
  });
  final void Function(String paneId) removePane;
  final void Function(String paneId, Json state) savePaneState;
  final void Function(String paneId) focusPane;
  final String? Function(String parentPaneId, Json state)? splitOmpChild;
  final bool Function(String workspaceId)? canLaunch;
  bool launchBlocked(String workspaceId) =>
      canLaunch?.call(workspaceId) == false;

  // Request controls can change without a new turn state. Notify only the
  // project frame, not the whole workbench or its tabs.
  final _requests = ValueNotifier<int>(0);
  Listenable get requests => _requests;
  final void Function(String)? reportMessage;
  final AgentBatchTimerFactory startBatchTimer;
  final Map<String, OmpChildView> _childViews = {};
  int _nextChildToken = 0;
  OmpChildView? childViewOf(String paneId) => _childViews[paneId];
  final Map<String, AgentLink> _links = {};
  final Map<String, AgentLink> _bySession = {};
  final _pendingStarts = <AgentLink>{};
  final _freshSelections = <AgentLink>{};
  final _earlyCloseFailures = <String, AgentCloseFailedParams>{};
  final List<StreamSubscription<Object?>> _subscriptions = [];
  final Set<StreamSubscription<AgentExitedParams>> _orphanSubscriptions = {};
  HostLink? _host;
  int _generation = 0;
  bool _disposed = false;
  AgentLink? linkOf(String paneId) => _links[paneId];

  final DraftQueue _draftQueue = DraftQueue();
  final DraftQueue _loadQueue = DraftQueue();
  bool _draftsDisabled = false;
  bool _resetting = false;
  String? _draftResetError;

  /// The host's draft store cannot be used: composer sends are refused until
  /// it is reset (design D4).
  bool get draftsDisabled => _draftsDisabled;

  /// Why the last **Reset draft storage** failed, or null.
  String? get draftResetError => _draftResetError;

  AgentLink _newLink({
    required String paneId,
    required String workspaceId,
    required String runtimeName,
    String? sessionId,
  }) {
    late final AgentLink link;
    link =
        AgentLink(
            paneId: paneId,
            workspaceId: workspaceId,
            runtimeName: runtimeName,
            sessionId: sessionId,
            draftQueue: _draftQueue,
            draftSend: _saveDraft,
            onDraftChanged: () {
              if (_owns(link)) _changed(link: link);
            },
          )
          ..draftStorageDisabled = _draftsDisabled
          .._nativeControlsNegotiated = _nativePeer(_host)
          .._ompHistoryNegotiated = _ompHistoryPeer(_host);
    return link;
  }

  Future<AgentDraftSaveResult> _saveDraft(AgentDraftSaveParams params) async {
    final host = _host;
    if (host == null || !host.hello.capabilities.contains(Capability.agent)) {
      throw const DraftHostLost();
    }
    try {
      final result = await host.draftSave(params);
      if (_current(host, _generation)) _setDraftsDisabled(false);
      return result;
    } on RpcException catch (e) {
      if (_current(host, _generation)) _noteUnavailable(e);
      rethrow;
    }
  }

  /// The host disables drafts with a message that starts `drafts are
  /// disabled` (`draft_store.dart`); a stall or a reset in progress answers
  /// `draft-unavailable` too, but a reset is only offered for the former.
  void _noteUnavailable(RpcException e) {
    if (e.reason == ErrorCode.draftUnavailable &&
        e.message.startsWith('drafts are disabled')) {
      _setDraftsDisabled(true);
    }
  }

  void _setDraftsDisabled(bool disabled) {
    if (_draftsDisabled == disabled) return;
    _draftsDisabled = disabled;
    for (final link in _links.values) {
      link.draftStorageDisabled = disabled;
    }
    _changed();
  }

  /// The draft store became available: links refused for being unavailable
  /// save once, and loads refused the same way are asked again.
  void _draftStoreReady() {
    _setDraftsDisabled(false);
    for (final link in _links.values.toList()) {
      if (link.composerHidden) continue;
      if (link.loadFailureCode == ErrorCode.draftUnavailable &&
          !link.draft.synced &&
          link.known &&
          link.sessionId != null) {
        unawaited(_loadDraft(link));
      }
      link.draft.retryUnavailable();
    }
  }

  /// A reset deleted every stored draft: each open composer, saved before or
  /// not, stores its text again.
  void _resaveAll() {
    for (final link in _links.values.toList()) {
      if (!link.composerHidden) link.draft.resave();
    }
  }

  /// **Reset draft storage**: after [confirm], asks the host to discard its
  /// draft store. Offered only while drafts are disabled.
  Future<void> resetDraftStorage(
    String paneId,
    Future<bool> Function() confirm,
  ) async {
    final host = _host;
    if (host == null || !_draftsDisabled || _resetting) return;
    if (!await confirm()) return;
    if (!_current(host, _generation) || !_draftsDisabled || _resetting) return;
    _resetting = true;
    _draftResetError = null;
    _changed();
    try {
      await host.draftReset();
      if (_current(host, _generation)) {
        _draftStoreReady();
        _resaveAll();
      }
    } on RpcException catch (e) {
      if (_current(host, _generation)) _draftResetError = _describe(e);
    } on ConnectionClosedException {
      if (_current(host, _generation)) detach();
    } finally {
      _resetting = false;
      _changed();
    }
  }

  /// Reads the stored draft of [link]'s session (at most 8 at a time). A draft
  /// that arrives after the user typed only raises the revision.
  Future<void> _loadDraft(AgentLink link) async {
    final host = _host;
    final id = link.sessionId;
    if (host == null || id == null || link.composerHidden) return;
    final generation = _generation;
    link.loadFailure = null;
    link.loadFailureCode = null;
    bool stale() =>
        !_current(host, generation) || !_owns(link) || link.composerHidden;
    try {
      final loaded = await _loadQueue.run(
        () => stale()
            ? Future<AgentDraftLoadResult?>.value()
            : host
                  .draftLoad(id)
                  .timeout(const Duration(seconds: 10))
                  .then<AgentDraftLoadResult?>((r) => r),
      );
      if (loaded == null || stale()) return;
      _setDraftsDisabled(false);
      if (loaded.text case final text? when !link.draft.edited) {
        link._setComposer(text);
      }
      link.draft.markSynced(loaded.revision);
    } on RpcException catch (e) {
      if (stale()) return;
      _noteUnavailable(e);
      link.loadFailure = draftFailureReason(e);
      link.loadFailureCode = e.reason;
    } on TimeoutException {
      if (stale()) return;
      link.loadFailure = draftFailureReason(TimeoutException(null));
    } on ConnectionClosedException {
      if (_current(host, generation)) detach();
      return;
    }
    // Text typed or kept before the load is saved above whatever is stored.
    link.draft.requestNow();
    _changed(link: link);
  }

  /// Shows a natively rejected steer that the host put back in the stored
  /// draft, while the composer is still empty with nothing unsaved.
  Future<void> _restoreRejectedSteer(AgentLink link) async {
    final host = _host;
    final id = link.sessionId;
    if (host == null || id == null || link.composerHidden) return;
    final generation = _generation;
    try {
      final loaded = await host
          .draftLoad(id)
          .timeout(const Duration(seconds: 10));
      if (!_current(host, generation) ||
          !_owns(link) ||
          link.composerHidden ||
          link.prompt.text.isNotEmpty ||
          link.draft.dirty) {
        return;
      }
      if (loaded.text case final text?) {
        link._setComposer(text);
        link.draft.markSynced(loaded.revision);
        _changed(link: link);
      }
    } on Object {
      // The text stays in the stored draft and returns on the next load.
    }
  }

  /// The chat panes in layout order, as the last [sync] gave them.
  List<String> _chatOrder = const [];

  /// A session id has one link with a composer: the first pane that names
  /// it and whose record does not name another workspace (D11). Runs again
  /// once the records are known; [loadDrafts] false leaves the drafts to the
  /// caller.
  void _assignComposerOwners({bool loadDrafts = true}) {
    final owners = <String, AgentLink>{};
    for (final paneId in _chatOrder) {
      final link = _links[paneId];
      final id = link?.sessionId;
      if (link == null || id == null) continue;
      final hidden =
          link.mismatch != null ||
          link.awaitingRecord ||
          !identical(owners.putIfAbsent(id, () => link), link);
      if (link.composerHidden == hidden) continue;
      link.composerHidden = hidden;
      if (hidden) {
        link.draft.unbind();
      } else if (loadDrafts && link.known && _host != null) {
        link.draft.bind(id);
        unawaited(_loadDraft(link));
      }
      link._present();
    }
  }

  void _changed({AgentLink? link, bool shell = true}) {
    if (_disposed) return;
    if (link != null) {
      link._present();
    } else {
      for (final linked in _links.values) {
        linked._present();
      }
    }
    if (shell) notifyListeners();
  }

  void _requestsChanged(AgentLink link) {
    link._waitingHint = false;
    _changed(link: link, shell: false);
    if (!_disposed) _requests.value++;
  }

  bool _current(HostLink host, int generation) =>
      !_disposed && identical(host, _host) && generation == _generation;
  bool _owns(AgentLink link) =>
      !link.abandoned && identical(_links[link.paneId], link);

  void attach(HostLink host) {
    detach();
    _host = host;
    for (final link in _links.values) {
      link._nativeControlsNegotiated = _nativePeer(host);
      link._ompHistoryNegotiated = _ompHistoryPeer(host);
    }
    final generation = _generation;
    void listen<T>(Stream<T> source, void Function(T) receive) {
      _subscriptions.add(
        source.listen((event) {
          if (_current(host, generation)) receive(event);
        }),
      );
    }

    listen(host.agentStates, (event) {
      final link = _bySession[event.sessionId];
      if (link == null ||
          event.seq <= link.seq ||
          link.streamFailed ||
          link._exit != null) {
        return;
      }
      final previousStatus = (
        link.statusLabel,
        link.folderStatus,
        link.waitingCount,
        exitWork(link.paneId),
      );
      if (link.runtimeKind == 'codex') {
        if (event.runId == null ||
            event.seq <= link.nativeSeq ||
            (link.runId != null && event.runId != link.runId)) {
          return;
        }
        link.nativeSeq = event.seq;
        link.runId = event.runId;
        link.turnId = event.turnId;
        link.questions.removeWhere(
          (_, q) =>
              q.request.parentThreadId == null &&
              q.request.turnId != event.turnId,
        );
      }
      if (link.runtimeKind == 'omp' &&
          link._ompHistoryNegotiated &&
          event.runId != null) {
        if (link.runId != null && link.runId != event.runId) return;
        link.runId = event.runId;
        link._ompChildren.removeWhere(
          (_, child) => child.rootThreadId != event.runId,
        );
      }
      link.seq = event.seq;
      link.state = event.state;
      link.applyingSettings = event.applyingSettings;
      if (event.delegated != null) link.delegated = event.delegated;
      if (link.state == AgentState.failed || link.state == AgentState.ended) {
        _retireRequests(link);
      } else {
        link._waitingHint =
            link.state == AgentState.waitingApproval ||
            (event.delegated?.waitingRequests ?? 0) > 0;
      }
      // Tools status rides the same sequence; a message without it changes nothing.
      if (event.tools != null) link.tools = event.tools;
      _changed(
        link: link,
        shell:
            previousStatus !=
            (
              link.statusLabel,
              link.folderStatus,
              link.waitingCount,
              exitWork(link.paneId),
            ),
      );
    });
    if (_nativePeer(host)) {
      listen(host.agentQuestions, (event) {
        final link = _bySession[event.sessionId];
        if (link == null ||
            !link._acceptsRequests ||
            event.seq <= link.nativeSeq ||
            event.runId != link.runId ||
            (event.parentThreadId == null && event.turnId != link.turnId)) {
          return;
        }
        link.nativeSeq = event.seq;
        if (link.questions.containsKey(event.requestId)) return;
        link.questions[event.requestId] = NativeQuestion(event);
        _requestsChanged(link);
      });
      listen(host.agentQuestionResolutions, (event) {
        final link = _bySession[event.sessionId];
        if (link == null ||
            event.seq <= link.nativeSeq ||
            event.runId != link.runId) {
          return;
        }
        link.nativeSeq = event.seq;
        final q = link.questions[event.requestId];
        if (q != null && q.request.turnId == event.turnId) {
          link.questions.remove(event.requestId);
          _requestsChanged(link);
        }
      });
    }
    listen(host.agentPermissionRequests, (event) {
      final link = _bySession[event.sessionId];
      if (link == null ||
          !link._acceptsRequests ||
          link._pendingPermissions.containsKey(event.requestId) ||
          (link._deferredPermissions?.any(
                (permission) => permission.request.requestId == event.requestId,
              ) ??
              false)) {
        return;
      }
      if (link.runtimeKind == 'codex' &&
          (link.runId == null ||
              !event.requestId.startsWith('${link.runId}:'))) {
        return;
      }
      final permission = AgentPermission(event);
      if (link.permissionReplyUnavailable != null) {
        permission.unavailable = true;
        permission.unavailableReason = 'Reply unavailable for this run';
      }
      link._pendingPermissions[event.requestId] = permission;
      link._placePermission(permission);
      _requestsChanged(link);
    });
    listen(host.agentPermissionResolutions, (event) {
      final link = _bySession[event.sessionId];
      final permission = link?._pendingPermissions.remove(event.requestId);
      if (link == null || permission == null) return;
      permission.resolution = event;
      permission.replying = false;
      _requestsChanged(link);
    });
    listen(host.agentStopResults, (event) {
      final link = _bySession[event.sessionId];
      if (link == null) return;
      // One current Stop outcome, replaced (not appended) by its late result.
      link.stopResult = event;
      link.stopping = false;
      _changed(link: link);
    });
    listen(host.agentTurnEnds, (event) {
      final link = _bySession[event.sessionId];
      if (link == null) return;
      link.sending = false;
      // Priority control may overtake the canonical turn/notice data. Keep
      // action metadata here; only the ordered channel appends the outcome.
      if (event.error == ErrorCode.authRequired) link.errorCode = event.error;
      if (event.nativeMessage != null &&
          (link.runtimeKind == 'codex' || link.runtimeKind == 'omp')) {
        link.error =
            '${event.nativeCode == null ? '' : '${event.nativeCode}: '}${event.nativeMessage}${event.nativeMessageTruncated ? ' [truncated]' : ''}';
      }
      _changed(link: link);
    });
    listen(host.agentExits, _exited);
    listen(host.agentCloseFailures, _closeFailed);
    if (host.hello.capabilities.contains(Capability.agent)) {
      listen<void>(host.draftStoreReady, (_) => _draftStoreReady());
    }
  }

  void _closeFailed(AgentCloseFailedParams event) {
    final link = _bySession.remove(event.sessionId);
    if (link == null) {
      // A start response and its terminal notification can share one read,
      // before the awaiting start binds the newly allocated session ID.
      // Every live native session owns a channel, so retain at most that cap.
      if (_pendingStarts.isNotEmpty &&
          _earlyCloseFailures.length < maxChannels) {
        _earlyCloseFailures[event.sessionId] = event;
      }
      return;
    }
    unawaited(link._events?.cancel());
    link._finishTranscript();
    link._events = null;
    link.closeRequested = false;
    // The service relinquished transport ownership, but the durable cleanup
    // gate still owns any survivors. Never restore a fictitious live session
    // or describe this as a successful close.
    link.phase = AgentLinkPhase.ended;
    link.state = AgentState.failed;
    link.sending = false;
    link.stopping = false;
    link._exit = null;
    link.errorCode = event.reason;
    _disablePermissions(link);
    _endChildren(link);
    if (link._ompHistoryNegotiated &&
        link.runtimeKind == 'omp' &&
        event.historyUnconfirmed != null) {
      link._historyUnconfirmed = event.historyUnconfirmed!.name;
    }
    final failure =
        'Agent termination not confirmed: ${event.reason}${event.message == null ? '' : ': ${event.message}'}';
    link.closeFailure = failure;
    link.error = link.streamFailed ? '${link.error}\n$failure' : failure;
    _changed(link: link);
  }

  void detach() {
    for (final link in _links.values) {
      link._finishTranscript();
    }
    _generation++;
    for (final sub in _subscriptions) {
      unawaited(sub.cancel());
    }
    _subscriptions.clear();
    _bySession.clear();
    _pendingStarts.clear();
    _earlyCloseFailures.clear();
    _host = null;
    for (final link in _links.values) {
      unawaited(link._events?.cancel());
      link._events = null;
      link._exit = null;
      link._releasing = null;
      link.connected = false;
      link._nativeControlsNegotiated = false;
      link.hostLost = true;
      link.saved = false;
      link.phase = AgentLinkPhase.ended;
      link.sending = false;
      link.stopping = false;
      link.draft.hostLost();
      _disablePermissions(link);
      _endChildren(link);
    }
    _changed();
  }

  void sync(Iterable<PaneNode> panes) {
    final ids = <String>{};
    final childIds = <String>{};
    for (final pane in panes) {
      if (pane.kind == ompChildKind) {
        childIds.add(pane.id);
        _childViews.putIfAbsent(pane.id, () => OmpChildView(pane));
        continue;
      }
      ids.add(pane.id);
      _links.putIfAbsent(
        pane.id,
        () =>
            _newLink(
                paneId: pane.id,
                workspaceId: pane.workspace ?? '',
                runtimeName: pane.state['runtimeName'] is String
                    ? pane.state['runtimeName']! as String
                    : 'Claude Code',
                sessionId: pane.state['sessionId'] is String
                    ? pane.state['sessionId']! as String
                    : null,
              )
              ..awaitingRecord = pane.state['sessionId'] is String
              ..runtimeKind = pane.state['runtimeKind'] is String
                  ? pane.state['runtimeKind']! as String
                  : 'claude-code'
              ..connected =
                  _host?.hello.capabilities.contains(Capability.agent) == true,
      );
    }
    _childViews.removeWhere((id, view) {
      if (childIds.contains(id)) return false;
      view.dispose();
      return true;
    });
    for (final link in _links.values.toList()) {
      if (ids.contains(link.paneId)) continue;
      _links.remove(link.paneId);
      link.abandoned = true;
      unawaited(link._events?.cancel());
      _endChildren(link);
      if (link.sessionId case final id?) {
        if (identical(_bySession[id], link)) _bySession.remove(id);
        final host = _host;
        if (host != null) {
          if (link._exit != null) {
            unawaited(_releaseExited(host, link));
          } else if (link.live) {
            _closeOrphan(host, id);
          }
        }
      }
      _disposeLink(link, store: true);
    }
    _chatOrder = [
      for (final pane in panes)
        if (pane.kind == agentChatKind) pane.id,
    ];
    _assignComposerOwners();
  }

  Future<void> restore() async {
    final host = _host;
    if (host == null || !host.hello.capabilities.contains(Capability.agent)) {
      return;
    }
    final generation = _generation;
    final candidates = _links.values
        .where((l) => !l.live && l.phase != AgentLinkPhase.pending)
        .toList();
    for (final link in candidates) {
      link.connected = true;
      link.hostLost = false;
      link.seq = -1;
      link.tools = null;
      link.closeRequested = false;
      link.state = AgentState.ended;
      link.known = false;
      link.saved = false;
      link.mismatch = null;
      link.savedPath = null;
      link.awaitingRecord = link.sessionId != null && !link.folderConfirmed;
    }
    _assignComposerOwners(loadDrafts: false);
    // The host answers with the records that fit one message and names the
    // ids it held back; those are asked for again (D11).
    final queue = candidates
        .map((l) => l.sessionId)
        .whereType<String>()
        .toSet()
        .toList();
    while (queue.isNotEmpty) {
      final chunk = queue.sublist(0, min(maxAgentRecordIds, queue.length));
      queue.removeRange(0, chunk.length);
      try {
        final records = await host.agentRecords(chunk);
        if (!_current(host, generation)) return;
        for (final link in candidates) {
          if (!_owns(link) ||
              link.live ||
              link.phase == AgentLinkPhase.pending) {
            continue;
          }
          final record = records.records[link.sessionId];
          if (record == null) continue;
          link.awaitingRecord = false;
          if (record.known && record.workspace == link.workspaceId) {
            link.folderConfirmed = true;
          }
          link.known = record.known;
          link.saved = record.known;
          link._continueUnavailable = record.continueUnavailable;
          link._historyUnconfirmed = record.historyUnconfirmed;
          if (record.known && record.workspace != link.workspaceId) {
            link.savedPath = record.targetPath;
            link.mismatch = record.workspace == null
                ? "This chat's session has no recorded folder, so it is "
                      'not continued here.'
                : "This chat's session started in "
                      '${folderName(record.workspace)}, so it is not '
                      'continued here.';
          }
        }
        final held = [
          for (final id in records.heldBack)
            if (chunk.contains(id)) id,
        ];
        if (held.length == chunk.length) {
          // Nothing came back: say so rather than ask forever.
          for (final link in candidates) {
            if (_owns(link) && held.contains(link.sessionId)) {
              link.error = "The host did not send this chat's saved record.";
            }
          }
        } else {
          queue.insertAll(0, held);
        }
      } on RpcException catch (e) {
        if (!_current(host, generation)) return;
        for (final link in candidates) {
          if (_owns(link)) link.error = _describe(e);
        }
      } on ConnectionClosedException {
        return;
      }
    }
    // Ownership is worked out again now that the records are known.
    _assignComposerOwners(loadDrafts: false);
    // Each restored composer shows its own session's stored draft; the loads
    // run in the background, so the pane is usable while they are out.
    for (final link in candidates) {
      if (!_owns(link) || link.live || link.composerHidden) continue;
      final id = link.sessionId;
      if (id == null || !link.known) {
        link.draft.unbind();
        continue;
      }
      link.draft.bind(id);
      unawaited(_loadDraft(link));
    }
    _changed();
  }

  bool _refuseNativePeer(AgentLink link, HostLink host, {String? runtimeKind}) {
    if ((runtimeKind ?? link.runtimeKind) != 'codex' || _nativePeer(host)) {
      return false;
    }
    try {
      requireCodexCapabilities(host.hello.capabilities);
    } on RpcException catch (error) {
      link.errorCode = error.reason;
      link.error = _describe(error);
    }
    _changed(link: link);
    return true;
  }

  Future<void> start(
    String paneId, {
    required String workspaceId,
    required String runtimeName,
    String? runtimeProfileId,
    String runtimeKind = 'claude-code',
    bool startAnyway = false,
  }) async {
    final host = _host;
    if (host == null ||
        _disposed ||
        launchBlocked(workspaceId) ||
        !host.hello.capabilities.contains(Capability.agent)) {
      return;
    }
    final previous = _links[paneId];
    if (previous != null &&
        (previous.live ||
            previous.phase == AgentLinkPhase.pending ||
            previous._draining)) {
      return;
    }
    if (runtimeKind == 'codex' && !_nativePeer(host)) {
      final refused =
          previous ??
          (_newLink(
              paneId: paneId,
              workspaceId: workspaceId,
              runtimeName: runtimeName,
            )
            ..runtimeKind = runtimeKind
            ..connected = true);
      _links.putIfAbsent(paneId, () => refused);
      _refuseNativePeer(refused, host, runtimeKind: runtimeKind);
      return;
    }
    final link =
        _newLink(
            paneId: paneId,
            workspaceId: workspaceId,
            runtimeName: runtimeName,
          )
          ..phase = AgentLinkPhase.pending
          ..state = AgentState.starting
          ..connected = true
          ..runtimeProfileId = runtimeProfileId
          ..runtimeKind = runtimeKind;
    // A conversation with a saved record owns its draft (it stays with that
    // session); only text that never had a record moves to the new one.
    if (previous != null && !previous.known) {
      link.prompt.value = previous.prompt.value;
    }
    _links[paneId] = link;
    _pendingStarts.add(link);
    if (previous != null) _disposeLink(previous, store: true);
    savePaneState(paneId, {
      'runtimeName': runtimeName,
      if (runtimeKind != 'claude-code') 'runtimeKind': runtimeKind,
    });
    _changed(link: link);
    final generation = _generation;
    try {
      final result = await host.startAgent(
        AgentStartParams(
          workspaceId: workspaceId,
          runtimeProfileId: runtimeProfileId,
          runtimeKind: runtimeKind,
          startAnyway: startAnyway,
        ),
      );
      if (!_current(host, generation) || !_owns(link)) {
        if (!_disposed) _closeOrphan(host, result.sessionId);
        return;
      }
      link.sessionId = result.sessionId;
      link.folderConfirmed = true;
      link.known = true;
      link.draft.bind(result.sessionId, storedRevision: 0);
      link.adapter = result.adapter;
      link.capabilities = result.capabilities;
      link.tools = result.tools;
      final earlyFailure = _earlyCloseFailures.remove(result.sessionId);
      if (earlyFailure != null) {
        _bySession[result.sessionId] = link;
        _closeFailed(earlyFailure);
      } else {
        _bind(host, link, result.eventChannel, generation);
      }
      savePaneState(paneId, {
        'sessionId': result.sessionId,
        'runtimeName': runtimeName,
        if (runtimeKind != 'claude-code') 'runtimeKind': runtimeKind,
      });
    } on RpcException catch (e) {
      if (_current(host, generation) && _owns(link)) _failed(link, e);
    } on ConnectionClosedException {
      if (_current(host, generation) && _owns(link)) detach();
    } finally {
      _pendingStarts.remove(link);
      if (_pendingStarts.isEmpty) _earlyCloseFailures.clear();
    }
    _changed(link: link);
  }

  Future<void> startAnyway(String paneId) async {
    final link = _links[paneId];
    if (link == null || !link.canStartAnyway) return;
    await start(
      paneId,
      workspaceId: link.workspaceId,
      runtimeName: link.runtimeName,
      runtimeProfileId: link.runtimeProfileId,
      runtimeKind: link.runtimeKind,
      startAnyway: true,
    );
  }

  Future<void> continueSession(
    String paneId, {
    Future<RuntimeSelection?> Function(RuntimeListResult profiles)?
    chooseProfile,
  }) async {
    final link = _links[paneId];
    final host = _host;
    if (link == null ||
        host == null ||
        !link.canContinue ||
        launchBlocked(link.workspaceId) ||
        _freshSelections.contains(link)) {
      return;
    }
    if (_refuseNativePeer(link, host)) {
      return;
    }
    final id = link.sessionId!;
    final existing = _bySession[id];
    if (existing != null && !identical(existing, link)) {
      focusPane(existing.paneId);
      return;
    }
    final generation = _generation;
    final wasSaved = link.saved;
    final oldState = link.state;
    final oldError = link.error;
    final oldErrorCode = link.errorCode;
    var choosing = false;
    void restoreSelection() {
      if (!_current(host, generation) ||
          !_owns(link) ||
          link.phase != AgentLinkPhase.pending) {
        return;
      }
      if (identical(_bySession[id], link)) _bySession.remove(id);
      link.phase = AgentLinkPhase.ended;
      link.state = oldState;
      link.saved = wasSaved;
    }

    void cancelSelection() {
      restoreSelection();
      link.error = oldError;
      link.errorCode = oldErrorCode;
      _changed(link: link);
    }

    // Reserve before the await so two Continue clicks cannot race a duplicate.
    _bySession[id] = link;
    link.runs++;
    link.phase = AgentLinkPhase.pending;
    link.saved = false;
    link.state = AgentState.starting;
    link.applyingSettings = false;
    link.error = null;
    link.errorCode = null;
    link.exitStop = false;
    link.closeFailure = null;
    link._resumeReason = null;
    link.streamFailed = false;
    link.seq = -1;
    link.nativeSeq = -1;
    link.runId = null;
    link._ompChildren.clear();
    link.delegated = null;
    link.turnId = null;
    link.steeringUnavailable = null;
    link.permissionReplyUnavailable = null;
    link._pendingPermissions.clear();
    link.stopResult = null;
    link.tools = null;
    _changed(link: link);
    try {
      AgentContinueResult result;
      try {
        result = await host.continueAgent(id);
      } on RpcException catch (error) {
        if (error.reason != ErrorCode.noRuntimeProfile ||
            chooseProfile == null) {
          rethrow;
        }
        choosing = true;
        if (!_current(host, generation) ||
            !_owns(link) ||
            link.phase != AgentLinkPhase.pending) {
          return;
        }
        final profiles = _compatibleRuntimes(
          await host.runtimeList(),
          link.runtimeKind,
        );
        if (!_current(host, generation) ||
            !_owns(link) ||
            link.phase != AgentLinkPhase.pending) {
          return;
        }
        if (launchBlocked(link.workspaceId)) return cancelSelection();
        final selected = await chooseProfile(profiles);
        if (!_current(host, generation) ||
            !_owns(link) ||
            link.phase != AgentLinkPhase.pending) {
          return;
        }
        if (selected == null || launchBlocked(link.workspaceId)) {
          return cancelSelection();
        }
        if (!selected.checked) {
          final current = _compatibleRuntimes(
            await host.runtimeList(),
            link.runtimeKind,
          );
          if (!_current(host, generation) ||
              !_owns(link) ||
              link.phase != AgentLinkPhase.pending) {
            return;
          }
          if (launchBlocked(link.workspaceId)) return cancelSelection();
          if (!current.profiles.any(
            (profile) => profile.id == selected.profile.id,
          )) {
            throw RpcException(
              ErrorCode.noRuntimeProfile,
              'The selected compatible runtime profile is unavailable. Choose or add a profile.',
            );
          }
        }
        result = await host.continueAgent(
          id,
          runtimeProfileId: selected.profile.id,
        );
      }
      if (!_current(host, generation) || !_owns(link)) {
        if (!_disposed && link.phase != AgentLinkPhase.ended) {
          _closeOrphan(host, id);
        }
        return;
      }
      link.transcript.clear();
      link.transcriptOrderError = null;
      link.adapter = result.adapter;
      link.capabilities = result.capabilities;
      link.tools = result.tools;
      _bind(host, link, result.eventChannel, generation);
    } on RpcException catch (e) {
      if (!_current(host, generation) || !_owns(link)) return;
      if (identical(_bySession[id], link)) _bySession.remove(id);
      if (choosing && e.reason == ErrorCode.noRuntimeProfile) {
        restoreSelection();
        link.error = _describe(e);
        link.errorCode = e.reason;
      } else {
        _failed(link, e);
      }
      if (e.reason == ErrorCode.turnRunning &&
          e.message.contains('already open')) {
        final owner = _links.values
            .where((l) => l.sessionId == id && l.live)
            .firstOrNull;
        if (owner != null) focusPane(owner.paneId);
      }
    } on ConnectionClosedException {
      if (_current(host, generation)) detach();
    }
    _changed(link: link);
  }

  RuntimeListResult _compatibleRuntimes(RuntimeListResult list, String kind) =>
      RuntimeListResult(
        profiles: list.profiles.where((p) => p.runtimeKind == kind).toList(),
        defaults: [?list.defaultFor(kind)],
      );

  Future<void> newSession(
    String paneId, {
    Future<RuntimeSelection?> Function(RuntimeListResult profiles)?
    chooseProfile,
    bool forcePicker = false,
    Future<bool> Function(String paneId, String reason)? confirmDraftLoss,
  }) async {
    final link = _links[paneId];
    final host = _host;
    if (link == null ||
        host == null ||
        !link.canNewSession ||
        launchBlocked(link.workspaceId) ||
        _refuseNativePeer(link, host) ||
        !_freshSelections.add(link)) {
      return;
    }
    final generation = _generation;
    bool current() =>
        _current(host, generation) &&
        _owns(link) &&
        link.canNewSession &&
        !launchBlocked(link.workspaceId);
    try {
      var list = await host.runtimeList();
      list = _compatibleRuntimes(list, link.runtimeKind);
      if (!current()) return;
      // A surviving explicit choice remains authoritative. Only a deleted
      // original choice rejoins the normal default/profile-picker flow.
      final selectedDefault = list.defaultFor(link.runtimeKind);
      var wanted = link.runtimeProfileId;
      if (!list.profiles.any((profile) => profile.id == wanted)) {
        wanted = selectedDefault?.available == true
            ? selectedDefault?.profileId
            : null;
      }
      var profile = forcePicker
          ? null
          : list.profiles.where((p) => p.id == wanted).firstOrNull;
      if (profile == null) {
        if (chooseProfile == null) {
          throw RpcException(
            ErrorCode.noRuntimeProfile,
            selectedDefault?.reason ?? 'The default runtime profile is unavailable. Choose or add a profile.',
          );
        }
        final selected = await chooseProfile(list);
        if (!current() || selected == null) return;
        // The picker can outlive profile edits. Never replace an explicit
        // selection that disappeared while the dialog was open.
        if (selected.checked) {
          profile = selected.profile;
        } else {
          list = _compatibleRuntimes(
            await host.runtimeList(),
            link.runtimeKind,
          );
          if (!current()) return;
          profile = list.profiles
              .where((p) => p.id == selected.profile.id)
              .firstOrNull;
        }
        if (profile == null) {
          throw RpcException(
            ErrorCode.noRuntimeProfile,
            'The selected runtime profile is unavailable. Choose or add a profile.',
          );
        }
      }
      // The profile is settled, so Cancel here loses nothing the user chose.
      // Last, the old draft: start() lets go of this link, and with it of any
      // text that could not be stored (agent-sessions, *New session with a
      // draft that cannot be stored*).
      if (!await _draftSafeToLeave(link, confirmDraftLoss) || !current()) {
        return;
      }
      await start(
        paneId,
        workspaceId: link.workspaceId,
        runtimeName: profile.name,
        runtimeKind: link.runtimeKind,
        runtimeProfileId: profile.id,
      );
    } on RpcException catch (e) {
      if (current()) _failed(link, e);
    } on ConnectionClosedException {
      if (_current(host, generation) && _owns(link)) detach();
    } finally {
      _freshSelections.remove(link);
    }
    _changed(link: link);
  }

  /// Stores [link]'s composer text (bounded at 2 s, as the quit flush is) and
  /// answers whether New session may replace it: true when the text is stored
  /// or there is none, otherwise [confirm] names the reason and the loss.
  /// Text that never had a saved record moves to the new session, so it is not
  /// lost either.
  Future<bool> _draftSafeToLeave(
    AgentLink link,
    Future<bool> Function(String paneId, String reason)? confirm,
  ) async {
    if (!link.known || link.composerHidden) return true;
    // An edit during the wait is sent by another flush: the answer must
    // describe the text as it is when the wait ends. The whole wait is 2 s.
    Future<void> store() async {
      String seen;
      do {
        seen = link.prompt.text;
        await link.draft.flush(timeout: const Duration(seconds: 2));
      } while (!_disposed && link.prompt.text != seen && link.draft.dirty);
    }

    try {
      await store().timeout(const Duration(seconds: 2));
    } on TimeoutException {
      // Still unsaved: named below.
    }
    if (_disposed || link.prompt.text.isEmpty) return true;
    // A save that is still out after the wait has no failure yet.
    final reason =
        link.unsavedReason ??
        (link.draft.dirty ? 'the host did not answer' : null);
    if (reason == null) return true;
    link.draftWarned = true;
    if (confirm == null) return false;
    final ok = await confirm(
      link.paneId,
      'Draft not saved: $reason. Its text will be lost.',
    );
    if (!ok) link.draftWarned = false;
    return ok;
  }

  Future<void> retry(
    String paneId, {
    Future<RuntimeSelection?> Function(RuntimeListResult profiles)?
    chooseProfile,
  }) async {
    final link = _links[paneId];
    if (link == null || !link.canRetry) return;
    if (link.phase == AgentLinkPhase.ended) {
      if (link.known) {
        await continueSession(paneId, chooseProfile: chooseProfile);
      } else {
        await newSession(paneId, chooseProfile: chooseProfile);
      }
    } else {
      // Retry is an explicit user action; it never discards an unsent draft.
      await send(paneId, link.lastPrompt!, retry: true);
    }
  }

  Future<void> openOmpChild(AgentLink link, AgentEvent activity) async {
    final host = _host;
    final session = link.sessionId;
    final run = link.runId;
    final key = activity.threadId;
    final ordinal = activity.childOrdinal;
    if (host == null ||
        !_owns(link) ||
        !link.live ||
        link.closeRequested ||
        !_ompHistoryPeer(host) ||
        session == null ||
        run == null ||
        key == null ||
        ordinal == null ||
        activity.rootThreadId != run ||
        link._ompChildren[key]?.rootThreadId != run) {
      return;
    }
    for (final entry in _childViews.entries) {
      final view = entry.value;
      if (view.rootSessionId == session &&
          view.runId == run &&
          view.childKey == key &&
          !view.ended) {
        focusPane(entry.key);
        return;
      }
    }
    final paneId = splitOmpChild?.call(link.paneId, {
      'rootSessionId': session,
      'childKey': key,
      'ordinal': ordinal,
    });
    final view = _childViews[paneId];
    if (view == null) return;
    final token = 'view-${++_nextChildToken}';
    view.bindRun(run: run, token: token, status: activity.status ?? '');
    try {
      final result = await host.agentChildHistory(
        AgentChildHistoryParams(
          sessionId: session,
          runId: run,
          childKey: key,
          viewToken: token,
        ),
      );
      if (!identical(_childViews[paneId], view) ||
          view.viewToken != token ||
          view.history != null ||
          result.status == AgentChildHistoryStatus.queued) {
        return;
      }
      view.failHistory(switch (result.reason) {
        'no-native-file' =>
          'OMP did not supply a session file for this subagent.',
        'native-file-unavailable' =>
          'the OMP subagent session file could not be read.',
        'native-reading-refused' => 'OMP rejected the read.',
        'native-read-timed-out' => 'OMP did not answer the read in time.',
        'native-transport-closed' ||
        'stale-child' => 'the source is no longer available.',
        _ => 'OMP did not return a usable snapshot.',
      });
    } on RpcException catch (error) {
      if (!identical(_childViews[paneId], view) ||
          view.viewToken != token ||
          view.history != null) {
        return;
      }
      view.failHistory(
        error.reason == ErrorCode.busy
            ? 'another history read is in progress.'
            : 'the subagent snapshot could not be read.',
      );
    } on ConnectionClosedException {
      if (!identical(_childViews[paneId], view)) return;
      view.end();
    }
  }

  bool _ompChildEvent(AgentLink link, AgentEvent event, int? textBytes) {
    final run = event.rootThreadId;
    final key = event.threadId;
    if (!link._ompHistoryNegotiated || run == null || key == null) return false;
    var rosterChanged = false;
    if (event.kind == AgentEventKind.child &&
        event.viewToken == null &&
        event.childOrdinal != null &&
        link._exit == null &&
        (link.runId == null || link.runId == run)) {
      // A roster frame may precede the control state. It can only open a
      // pane after that state confirms its run. Retain no child content here.
      final children = link._ompChildren;
      children.remove(key);
      if (children.length == 80) children.remove(children.keys.first);
      children[key] = event;
      rosterChanged = true;
    }
    for (final view in _childViews.values) {
      if (!view.ended &&
          view.rootSessionId == link.sessionId &&
          view.runId == run &&
          view.childKey == key) {
        view.add(event, textBytes: textBytes);
        break;
      }
    }
    return rosterChanged;
  }

  void _endChildren(AgentLink link) {
    if (link.runtimeKind != 'omp') return;
    link._ompChildren.clear();
    // The views belong to the pane that runs the session; a pane that only
    // names it (D11) leaves them alone.
    final runner = link.sessionId == null ? null : _bySession[link.sessionId];
    if (runner != null && !identical(runner, link)) return;
    for (final view in _childViews.values) {
      if (view.runId != null && view.rootSessionId == link.sessionId) {
        view.end();
      }
    }
  }

  void _bind(HostLink host, AgentLink link, int channel, int generation) {
    // Continue's reserved session can exit before its RPC continuation runs.
    // Never bind a released transport or replace its terminal diagnostic.
    if (link._releasing != null) return;
    final exit = link._exit;
    if (exit != null) {
      if (exit.reason == AgentExitReason.closed ||
          link.streamFailed ||
          exit.eventCount == 0) {
        unawaited(_releaseExited(host, link));
        return;
      }
    } else {
      if (link.phase != AgentLinkPhase.pending) return;
      link.phase = AgentLinkPhase.live;
    }
    link._receivedEvents = 0;
    link._settingsReceived = false;
    link._codexStatus = null;
    final codexSettings =
        link.runtimeKind == 'codex' &&
        host.hello.capabilities.contains(Capability.codexSessionSettings);
    link._lastPermissionPosition = 0;
    link._positionsNegotiated = host.hello.capabilities.contains(
      Capability.agentStreamOrder,
    );
    final ingress = AgentTextIngress((event, textBytes) {
      if (!_current(host, generation) || !_owns(link)) return;
      if (event.settings case final settings?) {
        final applied = settings.settings;
        final codexApplication =
            applied is RuntimeSettingsApplied &&
            applied.appliedBy == RuntimeSettingsApplication.codexThread;
        if (codexSettings
            ? !codexApplication || settings.codex == null
            : codexApplication || settings.codex != null) {
          return;
        }
        if (!link._settingsReceived) {
          link._settingsReceived = true;
          if (settings.settings case RuntimeSettingsApplied(
            appliedBy: RuntimeSettingsApplication.confirmed,
          )) {
            if (!link.capabilities.contains('settings')) {
              link.capabilities = [...link.capabilities, 'settings'];
            }
          }
          link.transcript.addSettings(link.runtimeKind, settings);
          link._trimDeferredHistory();
          link._present();
        }
        return;
      }
      if (event.kind == AgentEventKind.preparation ||
          event.kind == AgentEventKind.hookLines) {
        if (codexSettings) {
          (link._codexStatus ??= CodexSessionStatus()).accept(event);
          link._present();
        }
        return;
      }
      final childEvent = link.runtimeKind == 'omp' && event.isChild;
      if (childEvent) {
        if (_ompChildEvent(link, event, textBytes)) link._present();
      } else {
        link.transcript.add(event, textBytes: textBytes);
        link._trimDeferredHistory();
        link._present();
        // A natively rejected steer puts the text back in the saved draft.
        if (event.kind == AgentEventKind.notice &&
            event.toJson()['draftRestored'] == true) {
          unawaited(_restoreRejectedSteer(link));
        }
      }
    }, startTimer: startBatchTimer);
    link._ingress = ingress;
    link.saved = false;
    link.hostLost = false;
    _bySession[link.sessionId!] = link;
    link._events = host
        .attachAgent(link.sessionId!, channel, omp: link.runtimeKind == 'omp')
        .listen(
          (event) {
            if (!_current(host, generation) ||
                !_owns(link) ||
                !identical(link._ingress, ingress)) {
              return;
            }
            ingress.add(event);
            link._receivedEvents++;
            link._advancePermissions();
            _drainExited(host, link);
          },
          onError: (Object error) {
            if (!_current(host, generation) || !_owns(link)) return;
            link._finishTranscript();
            link.streamFailed = true;
            link.error = 'event stream error: $error';
            link.state = AgentState.failed;
            _disablePermissions(link);
            _endChildren(link);
            unawaited(link._events?.cancel());
            if (error is RpcException &&
                error.reason == ErrorCode.unknownSession) {
              // Attachment expiry can overtake a new start's binding. The
              // refusal proves there is no host owner to close or release.
              if (identical(_bySession[link.sessionId], link)) {
                _bySession.remove(link.sessionId);
              }
              link.phase = AgentLinkPhase.ended;
              link.sending = false;
              link.stopping = false;
              link._exit = null;
              link.errorCode = error.reason;
            } else if (link._exit != null) {
              unawaited(_releaseExited(host, link));
            } else {
              unawaited(
                host
                    .closeAgent(link.sessionId!)
                    .then<void>((_) {}, onError: (Object _) {}),
              );
            }
            _changed(link: link);
          },
          onDone: () {
            if (!_current(host, generation) || !_owns(link)) return;
            if (link._releasing != null) return;
            final exit = link._exit;
            if (exit != null && link._receivedEvents >= exit.eventCount) {
              _drainExited(host, link);
              return;
            }
            // A normal failed exit is complete at its final record count,
            // before release closes this channel. EOF before that count is
            // evidence of missing data, not successful draining.
            link._finishTranscript();
            link.streamFailed = true;
            link.error = 'event stream ended before final transcript delivery';
            link.state = AgentState.failed;
            _disablePermissions(link);
            _endChildren(link);
            if (exit != null) {
              unawaited(_releaseExited(host, link));
            } else {
              unawaited(
                host
                    .closeAgent(link.sessionId!)
                    .then<void>((_) {}, onError: (Object _) {}),
              );
            }
            _changed(link: link);
          },
        );
  }

  /// Sends [text]. A send of the composer's own text names the draft revision
  /// it carries and holds the submission guard until the result arrives; a
  /// Retry ([retry]) resends the last prompt and touches no draft.
  Future<void> send(String paneId, String text, {bool retry = false}) async {
    final link = _links[paneId];
    final host = _host;
    if (link == null || host == null || !link.canSend || text.trim().isEmpty) {
      return;
    }
    if (text.length > maxAgentPromptBytes ||
        utf8.encode(text).length > maxAgentPromptBytes) {
      link.errorCode = ErrorCode.invalidParams;
      link._resumeReason = null;
      link.error =
          '${ErrorCode.invalidParams}: '
          'Prompt exceeds 256 KiB. Please shorten the prompt and try again.';
      link._ingress?.flush();
      link.transcript.add(AgentEvent.notice(link.error!));
      link._trimDeferredHistory();
      _changed(link: link, shell: false);
      return;
    }
    final generation = _generation;
    final submission = !retry && text == link.prompt.text
        ? link.draft.beginSubmit()
        : null;
    link.sending = true;
    link._promptAdmitting = true;
    link.error = null;
    link.errorCode = null;
    link._resumeReason = null;
    link.lastPrompt = text;
    link.stopResult = null;
    // The host emits accepted prompts on the ordered event channel, including
    // when the adapter later fails. RPC rejection must not create user history.
    _changed(link: link);
    var submitted = false;
    var cleared = false;
    try {
      await host.promptAgent(
        AgentPromptParams(
          sessionId: link.sessionId!,
          text: text,
          draftRevision: submission?.revision,
          draftSynced: submission?.synced,
        ),
      );
      submitted = true;
      if (_current(host, generation) && _owns(link)) {
        link._lastAcceptedPrompt = text;
        final unchanged = submission != null
            ? link.draft.unchangedSince(submission)
            : false;
        // The host removed the draft with the accepted text; the composer
        // loses it too, unless the user changed it since Send.
        if (unchanged && link.prompt.text == text) {
          link._setComposer('');
          cleared = true;
        } else if (!retry && submission == null && link.prompt.text == text) {
          link.prompt.clear();
        }
      }
    } on RpcException catch (e) {
      if (!_current(host, generation) || !_owns(link)) return;
      link.errorCode = e.reason;
      link.error = _describe(e);
      link._ingress?.flush();
      link.transcript.add(AgentEvent.notice(link.error!));
      link._trimDeferredHistory();
    } on ConnectionClosedException {
      if (_current(host, generation)) detach();
    } finally {
      link._promptAdmitting = false;
      // Only accepted submissions wait for turn-ended to unlock Send. A local
      // failure must release the latch even when an unexpected error propagates.
      if (!submitted && _current(host, generation) && _owns(link)) {
        link.sending = false;
      }
      if (submission != null) {
        link.draft.endSubmit(submission, accepted: submitted, cleared: cleared);
      }
      _changed(link: link);
    }
  }

  Future<void> steer(String paneId, String text) async {
    final link = _links[paneId];
    final host = _host;
    if (link == null ||
        host == null ||
        !_nativePeer(host) ||
        !link.canSteer ||
        text.trim().isEmpty) {
      return;
    }
    if (utf8.encode(text).length > maxAgentPromptBytes) {
      link.error = 'Steering exceeds 256 KiB';
      _changed(link: link, shell: false);
      return;
    }
    final generation = _generation;
    final run = link.runId!;
    final submission = text == link.prompt.text
        ? link.draft.beginSubmit()
        : null;
    link.steering = true;
    link.error = null;
    _changed(link: link, shell: false);
    var accepted = false;
    var cleared = false;
    try {
      await host.steerAgent(
        AgentSteerParams(
          sessionId: link.sessionId!,
          runId: run,
          expectedTurnId: link.turnId!,
          text: text,
          draftRevision: submission?.revision,
          draftSynced: submission?.synced,
        ),
      );
      accepted = true;
      if (_current(host, generation) &&
          _owns(link) &&
          run == link.runId &&
          submission != null &&
          link.draft.unchangedSince(submission) &&
          link.prompt.text == text) {
        link._setComposer('');
        cleared = true;
      }
    } on RpcException catch (e) {
      if (!_current(host, generation) || !_owns(link)) return;
      link.error = _describe(e);
      if (e.reason == ErrorCode.methodNotAvailable) {
        link.steeringUnavailable = link.error;
      }
    } on TimeoutException {
      link.steeringUnavailable = 'Steering outcome unknown; not resent.';
      link.error = link.steeringUnavailable;
    } on ConnectionClosedException {
      if (_current(host, generation)) detach();
    } finally {
      if (submission != null) {
        link.draft.endSubmit(submission, accepted: accepted, cleared: cleared);
      }
      link.steering = false;
      _changed(link: link, shell: false);
    }
  }

  Future<void> answerQuestion(
    String paneId,
    NativeQuestion question,
    List<AgentQuestionAnswer> answers,
  ) async {
    final link = _links[paneId];
    final host = _host;
    final request = question.request;
    if (link == null ||
        host == null ||
        !_nativePeer(host) ||
        !link.live ||
        !link.connected ||
        !identical(link.questions[request.requestId], question) ||
        request.runId != link.runId ||
        (request.parentThreadId == null && request.turnId != link.turnId) ||
        question.replying ||
        question.unavailable != null) {
      return;
    }
    final generation = _generation;
    question.replying = true;
    link.error = null;
    _changed(link: link, shell: false);
    try {
      await host.answerAgentQuestion(
        AgentQuestionAnswerParams(
          sessionId: request.sessionId,
          runId: request.runId,
          requestId: request.requestId,
          turnId: request.turnId,
          answers: answers,
        ),
      );
      // Only the sequenced resolution retires a request. An ACK is admission.
    } on RpcException catch (e) {
      if (!_current(host, generation) || !_owns(link)) return;
      question.replying = false;
      if (e.reason == ErrorCode.unknownRequest) {
        if (link.questions.remove(request.requestId) != null) {
          _requestsChanged(link);
          return;
        }
      } else if (e.reason == ErrorCode.busy ||
          e.reason == ErrorCode.invalidParams) {
        link.error = _describe(e);
      } else {
        question.unavailable = _describe(e);
      }
    } on TimeoutException {
      question.unavailable = 'Answer outcome unknown; not resent.';
    } on ConnectionClosedException {
      if (_current(host, generation)) detach();
    }
    _changed(link: link, shell: false);
  }

  Future<void> stop(String paneId) async {
    final link = _links[paneId];
    final host = _host;
    if (link == null || host == null || !link.canStop) return;
    final generation = _generation;
    link.stopping = true;
    link.stopResult = null;
    _changed(link: link);
    try {
      await host.stopAgent(link.sessionId!);
    } on RpcException catch (e) {
      if (_current(host, generation) && _owns(link)) {
        link.stopping = false;
        link.error = _describe(e);
      }
    } on ConnectionClosedException {
      if (_current(host, generation)) detach();
    }
    _changed(link: link);
  }

  Future<void> replyPermission(
    String paneId,
    String requestId,
    String optionId,
  ) async {
    final link = _links[paneId];
    final host = _host;
    final permission = link?._pendingPermissions[requestId];
    if (link == null ||
        host == null ||
        (link.runtimeKind == 'codex' && !_nativePeer(host)) ||
        !link.connected ||
        permission == null ||
        !permission.pending ||
        permission.replying ||
        !permission.request.options.any((o) => o.optionId == optionId)) {
      return;
    }
    final generation = _generation;
    permission.replying = true;
    _changed(link: link, shell: false);
    try {
      await host.replyAgentPermission(
        AgentPermissionReplyParams(
          sessionId: link.sessionId!,
          requestId: requestId,
          optionId: optionId,
        ),
      );
    } on RpcException catch (e) {
      if (!_current(host, generation) || !_owns(link)) return;
      permission.replying = false;
      if (e.reason == ErrorCode.unknownRequest) {
        permission.resolution = AgentPermissionResolvedParams(
          sessionId: link.sessionId!,
          requestId: requestId,
          outcome: AgentPermissionOutcome.cancelled,
        );
        if (link._pendingPermissions.remove(requestId) != null) {
          _requestsChanged(link);
          return;
        }
      } else {
        link.error = _describe(e);
        if (link.runtimeKind == 'codex' &&
            e.reason == ErrorCode.methodNotAvailable) {
          link.permissionReplyUnavailable = link.error;
          for (final pending in link._pendingPermissions.values) {
            pending.unavailable = true;
            pending.unavailableReason = 'Reply unavailable for this run';
          }
        }
      }
    } on TimeoutException {
      if (!_current(host, generation) || !_owns(link)) return;
      permission.unavailable = true;
      link.error = 'Approval answer outcome unknown; not resent.';
      permission.unavailableReason = 'Reply status unavailable';
    } on ConnectionClosedException {
      if (_current(host, generation)) detach();
    }
    _changed(link: link, shell: false);
  }

  @override
  Future<Map<String, String>> warningsFor(List<String> paneIds) async {
    // Drafts are stored first, so only a draft that could not be stored is
    // named (agent-sessions "Closing with an unsaved draft says it will be
    // lost").
    await Future.wait([for (final id in paneIds) _storeDraft(id)]);
    final warnings = <String, String>{};
    for (final id in paneIds) {
      final link = _links[id];
      final running = _warnsOnClose(id);
      final unsaved = link?.unsavedReason;
      if (link != null) link.draftWarned = unsaved != null;
      if (!running && unsaved == null) continue;
      warnings[id] = [
        if (running) agentCloseWarning,
        if (running && link?.delegatedWork == true) exitWork(id)!,
        if (unsaved != null && link!.prompt.text.isEmpty)
          'Draft not saved: $unsaved. The cleared draft stays stored and '
              'returns when the session reopens.'
        else if (unsaved != null)
          'Draft not saved: $unsaved. Its text will be lost.',
      ].join(' ');
    }
    return warnings;
  }

  /// Flushes [paneId]'s draft unless it is already known to be unsaved.
  Future<void> _storeDraft(String paneId) async {
    final link = _links[paneId];
    if (link == null || link.composerHidden || !link.draft.bound) return;
    if (link.draft.failure != null) return;
    await link.draft.flush();
  }

  bool _warnsOnClose(String paneId) {
    final link = _links[paneId];
    if (link == null || !link.connected || !link.live) return false;
    // Submission can already be accepted while its ACK/state is in flight.
    // Preserve confirmation without deriving a speculative Running status.
    if (link.sending || link.delegatedWork) return true;
    return switch (link.state) {
      AgentState.running ||
      AgentState.waitingApproval ||
      AgentState.stopping => true,
      _ => false,
    };
  }

  @override
  Object? checkedWork(String paneId) {
    final link = _links[paneId];
    return (link, link?.runs);
  }

  /// Names a workspace (Scratch for null) as a warning shows it; the
  /// workbench sets it to its own folder naming.
  String Function(String? workspaceId) folderName = (id) => id ?? 'Scratch';

  /// The folder of the chat in [paneId], as a warning names it.
  String folderOf(String paneId) => folderName(_links[paneId]?.workspaceId);

  @override
  Future<void> closeConfirmed(String paneId) async {
    final link = _links[paneId];
    final host = _host;
    if (link != null) {
      // The confirmation covered the run checked just before this call;
      // Continue during the draft save below starts another, which stays.
      final runs = link.runs;
      // The draft is stored before the session closes; if that fails and the
      // confirmation did not name it, the pane stays with its text.
      await _storeDraft(paneId);
      if (!_owns(link) || link.runs != runs) return;
      if (link.unsavedReason != null && !link.draftWarned) {
        _changed(link: link);
        return;
      }
    }
    if (link != null && host != null && link._draining) {
      // Explicit dismissal may discard the transcript; the native process
      // already exited, so release rather than send close to a dead session.
      await link._events?.cancel();
      link._events = null;
      await _releaseExited(host, link);
      if (_owns(link) && !link._draining) removePane(paneId);
      return;
    }
    if (link == null || host == null || !link.live) {
      removePane(paneId);
      return;
    }
    if (link.closeRequested) return;
    final generation = _generation;
    link.closeRequested = true;
    link.phase = AgentLinkPhase.closing;
    link.error = null;
    _changed(link: link);
    try {
      // The host rechecks turn state now and owns cancel-before-terminate.
      // Never send a redundant Stop based on evidence from before a dialog.
      await host.closeAgent(link.sessionId!);
    } on RpcException catch (e) {
      if (_current(host, generation) && _owns(link)) {
        link.closeRequested = false;
        link.phase = AgentLinkPhase.live;
        link.error = _describe(e);
      }
    } on ConnectionClosedException {
      if (_current(host, generation)) detach();
    }
    _changed(link: link);
  }

  /// What an exit would end in [paneId]'s session, for the exit dialog: its
  /// turn, a pending permission reply, a stop or a prompt on its way. Null for
  /// a session that is not running work (the same evidence a pane close uses).
  String? exitWork(String paneId) {
    final link = _links[paneId];
    if (link == null || !_warnsOnClose(paneId)) return null;
    if (link.delegatedWork) return link.delegatedLabel;
    if (link.state == AgentState.waitingApproval) {
      return 'waiting for a permission reply';
    }
    if (link.state == AgentState.stopping || link.stopping) return 'stopping';
    if (link.state == AgentState.running) return 'running a turn';
    return 'sending a prompt';
  }

  /// The quit flush for drafts: every composer's unsaved text is sent and the
  /// call completes when each is stored or has failed, or after [timeout].
  Future<void> flushDrafts({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    await Future.wait([
      for (final link in _links.values.toList())
        if (!link.composerHidden && link.draft.bound)
          link.draft.flush(timeout: timeout),
    ]);
  }

  /// **Stop** in the exit dialog: closes [paneId]'s session as a confirmed
  /// close does, but its pane stays, *Saved, not running* (design D1). Returns
  /// the error when the host refuses the close; a later `agent/closeFailed`
  /// shows as [AgentLink.closeFailure].
  Future<String?> stopForExit(String paneId) async {
    final link = _links[paneId];
    final host = _host;
    if (link == null ||
        host == null ||
        !link.live ||
        link.closeRequested ||
        link.exitStop) {
      return null;
    }
    final generation = _generation;
    link.exitStop = true;
    link.phase = AgentLinkPhase.closing;
    link.error = null;
    _changed(link: link);
    try {
      // The host rechecks the turn and owns cancel-before-terminate.
      await host.closeAgent(link.sessionId!);
    } on RpcException catch (e) {
      if (_current(host, generation) && _owns(link)) {
        link.exitStop = false;
        link.phase = AgentLinkPhase.live;
        link.error = _describe(e);
        _changed(link: link);
        return link.error;
      }
    } on ConnectionClosedException {
      if (_current(host, generation)) detach();
    }
    _changed(link: link);
    return null;
  }

  void _exited(AgentExitedParams event) {
    final link = _bySession[event.sessionId];
    final host = _host;
    if (link == null || host == null || link._exit != null) return;
    final pending = link.phase == AgentLinkPhase.pending;
    link._exit = event;
    if (!pending && link._lastPermissionPosition > event.eventCount) {
      link._recordOrderError();
    }
    link.phase = AgentLinkPhase.ended;
    link.sending = false;
    link.stopping = false;
    link.saved = false;
    _disablePermissions(link);
    final dismiss =
        link.closeRequested && event.reason == AgentExitReason.closed;
    link.closeRequested = false;
    if (link._ompHistoryNegotiated &&
        link.runtimeKind == 'omp' &&
        event.reason == AgentExitReason.closed) {
      link._historyUnconfirmed = event.historyUnconfirmed?.name;
    }
    // A session stopped from the exit dialog keeps its pane and its record.
    if (link.exitStop && event.reason == AgentExitReason.closed) {
      link.saved = link.known;
    }
    if (!link.streamFailed) {
      link.state = event.reason == AgentExitReason.failed
          ? AgentState.failed
          : AgentState.ended;
      if (event.reason == AgentExitReason.failed) {
        link.errorCode = event.error;
        link._resumeReason = event.resumeReason;
        link.error =
            '${event.error ?? 'Agent failed'}${event.status == null ? '' : ' (status ${event.status})'}${event.resumeReason == null ? '' : ': ${event.resumeReason}'}${event.message == null ? '' : ': ${event.message}'}';
      }
    }
    // Keep the terminal notification reserved until Continue has returned its
    // channel. Releasing sooner could enable another run before that earlier
    // continuation binds. Explicit dismissal can still release immediately.
    if (!pending) {
      if (event.reason == AgentExitReason.closed || link.streamFailed) {
        // Intentional close or a failed decoder cannot consume a final count.
        unawaited(_releaseExited(host, link));
      } else {
        _drainExited(host, link);
      }
    }
    if (dismiss) {
      removePane(link.paneId);
      if (link.historyWarning case final warning?) reportMessage?.call(warning);
    }
    _changed(link: link);
  }

  void _drainExited(HostLink host, AgentLink link) {
    final exit = link._exit;
    if (exit != null && link._receivedEvents >= exit.eventCount) {
      unawaited(_releaseExited(host, link));
    }
  }

  Future<void> _releaseExited(HostLink host, AgentLink link) {
    final releasing = link._releasing;
    if (releasing != null) return releasing;
    final exit = link._exit;
    if (exit == null) return Future.value();
    link._finishTranscript();
    _endChildren(link);
    final generation = _generation;
    return link._releasing =
        () async {
          try {
            await host.releaseAgent(exit.sessionId);
          } on RpcException catch (error) {
            // Consumer cancellation may already have relinquished the host owner.
            if (error.reason != ErrorCode.unknownSession) {
              if (_current(host, generation)) link.error = _describe(error);
              return;
            }
          } on ConnectionClosedException {
            if (_current(host, generation)) detach();
            return;
          }
          if (!_current(host, generation)) return;
          if (identical(_bySession[exit.sessionId], link)) {
            _bySession.remove(exit.sessionId);
          }
          link._exit = null;
          final events = link._events;
          link._events = null;
          await events?.cancel();
          if (!_owns(link) ||
              link.runtimeKind != 'omp' ||
              !link._ompHistoryNegotiated) {
            return;
          }
          try {
            final records = await host.agentRecords([exit.sessionId]);
            if (!_current(host, generation) || !_owns(link)) return;
            final record = records.records[exit.sessionId];
            link._continueUnavailable = record?.continueUnavailable;
            if (exit.historyUnconfirmed != OmpHistoryWarning.storeWriteFailed) {
              link._historyUnconfirmed = record?.historyUnconfirmed;
            }
          } on RpcException catch (error) {
            if (_current(host, generation) && _owns(link)) {
              link.error = _describe(error);
            }
          } on ConnectionClosedException {
            if (_current(host, generation)) detach();
          }
        }().whenComplete(() {
          if (_current(host, generation)) {
            link._releasing = null;
            _changed(link: link);
          }
        });
  }

  void _failed(AgentLink link, RpcException error) {
    link.phase = AgentLinkPhase.ended;
    link.state = AgentState.failed;
    link.errorCode = error.reason;
    link.error = _describe(error);
  }

  static String _describe(RpcException error) {
    final resume = error.data['resumeReason'];
    return '${error.reason}${resume == null ? '' : ': $resume'}${error.message.isEmpty ? '' : ': ${error.message}'}';
  }

  void _disablePermissions(AgentLink link) {
    link.runId = null;
    link.turnId = null;
    _retireRequests(link);
  }

  void _retireRequests(AgentLink link) {
    link.delegated = null;
    link.questions.clear();
    link._waitingHint = false;
    for (final permission in link._pendingPermissions.values) {
      permission.unavailable = true;
    }
    link._pendingPermissions.clear();
  }

  void _closeOrphan(HostLink host, String sessionId) {
    late final StreamSubscription<AgentExitedParams> sub;
    sub = host.agentExits.where((e) => e.sessionId == sessionId).listen((_) {
      _orphanSubscriptions.remove(sub);
      unawaited(sub.cancel());
      unawaited(
        host.releaseAgent(sessionId).then<void>((_) {}, onError: (Object _) {}),
      );
    });
    _orphanSubscriptions.add(sub);
    unawaited(
      host
          .closeAgent(sessionId)
          .then<void>(
            (_) {},
            onError: (Object _) {
              _orphanSubscriptions.remove(sub);
              unawaited(sub.cancel());
            },
          ),
    );
  }

  /// Lets go of [link]. With [store], what is unsaved in its composer is
  /// sent first, so a pane that goes away keeps its draft.
  void _disposeLink(AgentLink link, {bool store = false}) {
    link._ingress?.discard();
    if (store && !_disposed) {
      unawaited(link.draft.finish());
    } else {
      link.draft.dispose();
    }
    try {
      SchedulerBinding.instance.addPostFrameCallback((_) => link.dispose());
      SchedulerBinding.instance.ensureVisualUpdate();
    } on Object {
      link.dispose();
    }
  }

  @override
  void dispose() {
    detach();
    _disposed = true;
    for (final sub in _orphanSubscriptions) {
      unawaited(sub.cancel());
    }
    _orphanSubscriptions.clear();
    for (final link in _links.values) {
      _disposeLink(link);
    }
    _links.clear();
    for (final view in _childViews.values) {
      view.dispose();
    }
    _childViews.clear();
    _requests.dispose();
    super.dispose();
  }
}
