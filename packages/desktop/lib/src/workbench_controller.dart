import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show FocusManager;
import 'package:host_protocol/host_protocol.dart';

import 'agent/agent_controller.dart';
import 'agent/agent_text_ingress.dart';
import 'agent/omp_child_view.dart';
import 'cleanup_controller.dart';
import 'folder_picker.dart';
import 'host_link.dart';
import 'layout_geometry.dart';
import 'layout_saver.dart';
import 'project_status.dart';
import 'terminal/terminal_controller.dart';
import 'terminal/terminal_surface.dart';
import 'view_closer.dart';

export 'agent/agent_controller.dart' show agentChatKind;
export 'agent/omp_child_view.dart' show ompChildKind;

part 'project_discovery.dart';

typedef ViewCloserOf = ViewCloser Function(WorkbenchController controller);

/// A view kind registered in the desktop (design D7).
class ViewKind {
  const ViewKind(
    this.id,
    this.label, {
    required this.needsWorkspace,
    this.closer,
  });

  final String id;
  final String label;
  final bool needsWorkspace;

  /// The owner of this kind's close lifecycle, or null for plain views.
  final ViewCloserOf? closer;
}

/// One pane a close would end running work in, and why.
/// One pane a close warning names: its title, its folder (see
/// [WorkbenchController.folderName]) and what closing it would end.
typedef CloseWarning = ({
  String paneId,
  String title,
  String folder,
  String reason,
});

/// Asks the user to confirm a close that warns; true to go on.
typedef ConfirmClose = Future<bool> Function(List<CloseWarning> warnings);

/// What a Terminal launch did.
enum TerminalLaunchKind {
  opened,

  /// The host or the app cannot run terminals; [TerminalLaunch.message] says why.
  unavailable,

  /// The default profile is missing: the user picks one.
  chooseProfile,

  /// There is no profile at all: the user adds one.
  noProfile,

  /// The profile list could not be fetched.
  failed,
}

/// The surface a launch opens in, fixed when the launch starts: a record so
/// that Scratch (`workspace: null`) differs from no target given (design D8).
typedef LaunchTarget = ({String? workspace});

/// The saved folders shown together in a removal decision. Only this
/// snapshot, never a later expansion of the group, can be confirmed.
final class ProjectRemoval {
  ProjectRemoval._(
    this._connection,
    this.members,
    this.unreadable,
    this.blockers,
  );

  final int _connection;
  final List<WorkspaceRecord> members;
  final Set<String> unreadable;
  final List<({WorkspaceRecord row, int tabs, int pending})> blockers;

  String get _group => members.first.membership!.group;
  int get _generation => members.first.generation!;
}

class TerminalLaunch {
  const TerminalLaunch(
    this.kind, {
    this.profiles = const [],
    this.missingDefault,
    this.message,
    this.target,
  });

  final TerminalLaunchKind kind;
  final List<ShellProfile> profiles;

  /// The surface the launch opens in; a profile choice passes it back.
  final LaunchTarget? target;

  /// The name (or id) of the default profile that is no longer there.
  final String? missingDefault;
  final String? message;
}

const String workspaceOverviewKind = 'workspace-overview';

/// A terminal pane: `item` is a fresh UUID per launch, `state` is
/// `{profileId, profileName}` (design D8).
const String terminalKind = 'terminal';

ViewCloser _terminalCloser(WorkbenchController c) => c.terminals;
ViewCloser _agentCloser(WorkbenchController c) => c.agents;

enum AgentLaunchKind {
  opened,
  unavailable,
  noWorkspace,
  chooseProfile,
  noProfile,
  failed,
}

class AgentLaunch {
  const AgentLaunch(
    this.kind, {
    this.profiles = const [],
    this.message,
    this.workspaceId,
    this.runtimeList,
    this.missingDefault = false,
  });
  final AgentLaunchKind kind;
  final RuntimeListResult? runtimeList;
  final bool missingDefault;
  final List<RuntimeProfile> profiles;
  final String? message;
  final String? workspaceId;
}

/// The registered kinds. The Workspace overview is offered by the launcher
/// as it is; the terminal has entries of its own there.
const List<ViewKind> registeredViews = [
  ViewKind(workspaceOverviewKind, 'Workspace overview', needsWorkspace: true),
  ViewKind(
    terminalKind,
    'Terminal',
    needsWorkspace: false,
    closer: _terminalCloser,
  ),
  ViewKind(
    agentChatKind,
    'Claude Code',
    needsWorkspace: true,
    closer: _agentCloser,
  ),
  ViewKind(ompChildKind, 'Subagent', needsWorkspace: true),
];

/// The registered kinds the launcher offers as one plain entry each.
Iterable<ViewKind> get launcherViews => registeredViews.where(
  (k) => k.id != terminalKind && k.id != agentChatKind && k.id != ompChildKind,
);

ViewKind? viewKindOf(String id) {
  for (final k in registeredViews) {
    if (k.id == id) return k;
  }
  return null;
}

String _uuid() {
  final random = Random.secure();
  final bytes = [for (var i = 0; i < 16; i++) random.nextInt(256)];
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')];
  return '${hex.sublist(0, 4).join()}-${hex.sublist(4, 6).join()}-'
      '${hex.sublist(6, 8).join()}-${hex.sublist(8, 10).join()}-'
      '${hex.sublist(10).join()}';
}

String _randomId(String prefix) {
  final random = Random.secure();
  final bits = [
    for (var i = 0; i < 6; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ];
  return '$prefix-${bits.join()}';
}

/// The workbench: the working-set layout, the workspaces and their cleanup
/// state, over a [HostLink] that may come and go (Restart host keeps the
/// in-memory layout).
class WorkbenchController extends ChangeNotifier {
  WorkbenchController({
    required this._picker,
    String Function(String prefix)? newId,
    TerminalSurfaceFactory? surfaceFactory,
    AgentBatchTimerFactory startAgentBatchTimer = Timer.new,
    String? scratchPath,
  }) : _newId = newId ?? _randomId,
       _hasEngine = surfaceFactory != null,
       scratchPath = scratchPath ?? defaultScratchPath() {
    _saver = LayoutSaver(save: _save);
    _saver.addListener(_onSaverChanged);
    terminals = TerminalController(
      surfaceFactory: surfaceFactory ?? _noSurface,
      removePane: _onPaneClosed,
      launchBlockedReason: launchBlockedReason,
    );
    terminals.addListener(notifyListeners);
    terminals.addListener(_onTerminals);
    agents = AgentController(
      startBatchTimer: startAgentBatchTimer,
      removePane: _onPaneClosed,
      splitOmpChild: _splitOmpChild,
      reportMessage: _showMessage,
      canLaunch: (id) => !_frozen && launchBlockedReason(id) == null,
      savePaneState: (id, state) {
        if (removingProject) {
          (_heldPaneChanges ??= {})[id] = state;
          return;
        }
        final d = _doc;
        if (d != null && d.pane(id) != null) _commit(d.setPaneState(id, state));
      },
      focusPane: focusPane,
    );
    agents.folderName = folderName;
    agents.addListener(notifyListeners);
    agents.addListener(_onTerminals);
  }

  final bool _hasEngine;

  static TerminalSurface _noSurface({int scrollbackLimit = 0}) =>
      throw StateError('no terminal engine');

  /// The terminal panes' links.
  late final TerminalController terminals;
  late final AgentController agents;
  RuntimeListResult? _runtimes;
  RuntimeListResult? get runtimes => _runtimes;
  String? _runtimeListError;
  String? get runtimeListError => _runtimeListError;

  final FolderPicker _picker;
  final String Function(String prefix) _newId;
  late final LayoutSaver _saver;

  HostLink? _link;
  int _generation = 0;
  bool _disposed = false;
  final List<StreamSubscription<Object?>> _subscriptions = [];

  WorkbenchDocument? _doc;
  bool _loading = false;
  String? _loadError;
  String? _restoreError;
  bool _restoreDismissed = false;
  final _unreadable = <String?, String>{};
  int _storedRevision = 0;
  String? _upgradeNotice;

  /// The user dismissed the upgrade notice: every save from here on asks the
  /// host to clear it.
  bool _noticeDismissed = false;
  String? _message;
  bool _reconciling = false;
  int _unresolvedWorkspaces = 0;

  /// The desktop asks `app/previousExit` once, for its first host connection;
  /// Restart host and a second host never ask or show it again.
  bool _previousExitAsked = false;
  PreviousExitResult? _previousExit;
  bool _previousExitDismissed = false;
  ProfileListResult? _profiles;

  /// Names of every profile seen, to name a default that was removed.
  final Map<String, String> _profileNames = {};

  List<WorkspaceRecord> _workspaces = const [];
  final Set<String> _hiddenPanels = {};
  final Set<String> _editedPanels = {};

  /// The side panel widths, one for every folder (ADR 0024); null is the
  /// window-size default. Kept beside the hidden panels and sent with every
  /// save, so a stale resend carries them too.
  final Map<PanelSide, double?> _panelWidths = {
    PanelSide.sidebar: null,
    PanelSide.sessions: null,
  };
  final Set<PanelSide> _editedWidths = {};
  final _pages = <(String, ProjectListKind), ProjectPages>{};
  final _checkingPlacement = <String, ProjectMembership>{};
  final _pendingChecks = <String>{};
  final _failedChecks = <String, String>{};
  NotOpened? _notOpened;
  int _previewSerial = 0;
  Completer<void>? _previewBusy;
  WorktreePreview? _creating;
  int _navigation = 0;
  final Map<String, int> _seq = {};

  /// Per workspace: the `cleanupRevision` its cleanup fields were applied at.
  final Map<String, int> _cleanupOf = {};

  /// The `cleanupRevision` of the newest whole list applied (load or list).
  int _listApplied = 0;
  int _latestStateRevision = 0;
  int _listRequested = 0;
  bool _listing = false;
  bool _listLoaded = false;
  final _launches = <String, int>{};
  bool _flushingRemoval = false;
  ProjectRemoval? _awaitingForget;
  Map<String, Json?>? _heldPaneChanges;

  bool get removingProject => _flushingRemoval || _awaitingForget != null;

  /// Removed ids: the host never reuses one, so a list answer taken before
  /// the remove must not add it back.
  final Set<String> _removed = {};

  /// `workspace/changed` records that arrived while `workbench/load` was
  /// out: applied once its snapshot is installed, or a resolution published
  /// meanwhile would be lost under the snapshot. Null when not loading.
  List<WorkspaceChanged>? _heldChanges;

  /// Every surface, the selection and the sidebar state, or null until the
  /// first load (design D7).
  WorkbenchDocument? get document => _doc;

  /// The selected surface, or null until the first load.
  LayoutDocument? get layout => _doc?.selectedSurface;

  /// The selected workspace, or null for Scratch.
  String? get selectedWorkspace => _doc?.selected;

  /// The ratio of split [splitId] in whichever surface holds it.
  double? ratioOf(String splitId) {
    final at = _doc?.surfaceOfSplit(splitId);
    return at == null
        ? null
        : _doc!.surface(at.workspace).splitNode(splitId)?.ratio;
  }

  /// Whether [paneId] is the focused pane of its own surface.
  bool focusedInSurface(String paneId) {
    final at = _doc?.surfaceOf(paneId);
    return at != null && _doc!.surface(at.workspace).focusedPane == paneId;
  }

  List<WorkspaceRecord> get workspaces => _workspaces;
  LayoutSaver get saver => _saver;
  HelloResult? get hello => _link?.hello;
  bool get connected => _link != null;
  bool get codexSessionSettings =>
      _link?.hello.capabilities.contains(Capability.codexSessionSettings) ??
      false;
  bool get loading => _loading;

  /// Why the workbench could not be loaded, or null.
  String? get loadError => _loadError;

  /// Set when stored tabs could not be restored: each surface's name and
  /// reason (design D3).
  String? get restoreNotice {
    if (_restoreDismissed || (_restoreError == null && _unreadable.isEmpty)) {
      return null;
    }
    return [
      ?_restoreError,
      for (final entry in _unreadable.entries)
        'The saved tabs of ${folderName(entry.key)} could not be '
            'restored: ${entry.value}. They are kept until a tab there is saved.',
    ].join('\n');
  }

  /// What the store upgrade did with the saved tabs, until dismissed.
  String? get upgradeNotice => _upgradeNotice;

  /// The last operation's problem (a limit, a failed open ...), or null.
  String? get message => _message;

  /// The host is still cleaning up after the previous session.
  bool get reconciling => _reconciling;

  /// Show *Kumiko did not close normally last time*: the first host reported
  /// that the previous instance did not record a quit, reconciliation has
  /// ended and the user has not dismissed it (execution-host, design D5).
  bool get previousExitNoticeVisible =>
      !_reconciling &&
      !_previousExitDismissed &&
      _previousExit?.kind == PreviousExitKind.unexpected;

  /// Workspaces with *cleanup unresolved* in the newest `cleanup/state`: the
  /// outcome the notice states.
  int get unresolvedWorkspaces => _unresolvedWorkspaces;

  void dismissPreviousExit() {
    _previousExitDismissed = true;
    notifyListeners();
  }

  WorkspaceRecord? workspace(String id) {
    for (final w in _workspaces) {
      if (w.id == id) return w;
    }
    return null;
  }

  // --- connecting ---------------------------------------------------------

  Future<void> attach(HostLink link) async {
    final generation = ++_generation;
    _detachLink();
    _listLoaded = false;
    _link = link;
    terminals.attach(link);
    agents.attach(link);
    _runtimes = null;
    _runtimeListError = null;
    _profiles = null;
    _loadError = null;
    _loading = _doc == null;
    _listRequested = 0;
    _latestStateRevision = 0;
    _heldChanges = [];
    _reconciling = link.hello.state == HostState.reconciling;
    _subscriptions
      ..add(link.cleanupStates.listen(_onCleanupState))
      ..add(link.workspaceChanges.listen(_onWorkspaceChanged));
    notifyListeners();
    if (terminalsUnavailableReason == null) unawaited(refreshProfiles());
    if (agentsUnavailableReason == null) unawaited(refreshRuntimes());
    final firstHost = !_previousExitAsked;
    _previousExitAsked = true;
    // A replacement host (Restart host) never shows the first host's notice,
    // dismissed or not.
    if (!firstHost) _previousExit = null;
    if (firstHost && link.hello.capabilities.contains(Capability.lifecycle)) {
      unawaited(_askPreviousExit(link, generation));
    }

    WorkbenchLoadResult result;
    ProjectPreferencesResult preferences;
    try {
      // A stale preference read invalidates the entire load. Start over
      // once; a second race leaves saving disabled rather than looping.
      for (var attempt = 0; ; attempt++) {
        result = await link.workbenchLoad();
        if (_stale(generation)) return;
        try {
          preferences = await link.projectPreferences(result.revision);
          break;
        } on RpcException catch (e) {
          if (_stale(generation)) return;
          if (e.reason != ErrorCode.staleRevision || attempt != 0) rethrow;
        }
      }
    } on RpcException catch (e) {
      if (_stale(generation)) return;
      _failLoad(e.message.isEmpty ? e.reason : e.message);
      return;
    } on ConnectionClosedException {
      if (_stale(generation)) return;
      _failLoad('the host is gone');
      return;
    }
    if (_stale(generation)) return;

    final known = {for (final w in result.workspaces) w.id};
    if (!known.containsAll(preferences.hiddenPanels)) {
      _failLoad('panel preferences refer to an unknown workspace');
      return;
    }
    // Keep unsaved toggles across Restart host, not stale preferences for
    // unrelated folders. An older host snapshot is replaced as a whole.
    _editedPanels.retainAll(known);
    if (result.revision >= _saver.acknowledged) {
      _hiddenPanels.retainAll(_editedPanels);
      for (final id in preferences.hiddenPanels) {
        if (!_editedPanels.contains(id)) _hiddenPanels.add(id);
      }
      // A width edited since the last acknowledged save keeps its local
      // value; the other side takes the stored one.
      final stored = preferences.panelWidths;
      if (!_editedWidths.contains(PanelSide.sidebar)) {
        _panelWidths[PanelSide.sidebar] = stored?.sidebar;
      }
      if (!_editedWidths.contains(PanelSide.sessions)) {
        _panelWidths[PanelSide.sessions] = stored?.sessions;
      }
    } else {
      _hiddenPanels.retainAll(known);
    }
    _workspaces = [...result.workspaces];
    _seq
      ..clear()
      ..addEntries(result.workspaces.map((w) => MapEntry(w.id, w.seq)));
    _cleanupOf
      ..clear()
      ..addEntries(
        result.workspaces.map((w) => MapEntry(w.id, result.cleanupRevision)),
      );
    _listApplied = result.cleanupRevision;
    final held = _heldChanges ?? const [];
    _heldChanges = null;
    for (final e in held) {
      _applyRecord(e.workspace, e.cleanupRevision);
    }
    // A `cleanup/state` that arrived while the load was out may be newer.
    _latestStateRevision = max(_latestStateRevision, result.cleanupRevision);
    _listLoaded = true;
    _saver.raiseCounter(result.revision);
    _storedRevision = result.revision;
    _unreadable.clear();
    for (final u in result.unreadable) {
      _unreadable[u.workspace] = u.reason;
    }

    // A disconnect is not a refusal. Keep edits locked until load and
    // preferences agree on what survived. Do not retry the deletion or
    // turn the host's selection change into another layout save.
    if (_awaitingForget case final pending?) {
      for (final row in pending.members) {
        if (!known.contains(row.id)) _removed.add(row.id);
      }
      _selectStored(_doc!.repairSelection(known).selected);
      _awaitingForget = null;
      _message = null;
    }
    final first = _doc == null;
    if (first) {
      try {
        _doc = workbenchFromJson(result.workbench);
      } on LayoutInvalid catch (e) {
        _restoreError = 'The saved tabs could not be restored: ${e.reason}.';
      }
      _upgradeNotice = upgradeNoticeText(result.upgradeNotice);
      _doc ??= const WorkbenchDocument.initial();
    }
    _loading = false;
    final repaired = _doc!.repairSelection(known);
    final repairedChanged = _encode(repaired) != _encode(_doc!);
    _doc = repaired;
    if (repairedChanged) {
      _saver.change(workbenchToJson(repaired));
    } else if (!first) {
      // The in-memory layout survived a lost host: save it when it is dirty
      // or the new host stores an older one.
      if (_saver.dirty) {
        _saver.retry();
      } else if (result.revision < _saver.acknowledged) {
        _saver.change(workbenchToJson(repaired));
      }
    }
    _applyHeldPaneChanges();
    terminals.sync({
      for (final p in _doc!.panes)
        if (p.kind == terminalKind) p.id,
    });
    _syncAgents(_doc!);
    if (_doc!.panes.any((pane) => pane.kind == agentChatKind)) {
      unawaited(refreshRuntimes());
    }
    await agents.restore();
    if (_stale(generation)) return;
    notifyListeners();
    if (_latestStateRevision > _listApplied) unawaited(_refreshList());
  }

  /// An answer that cannot be had (the host refuses it or is gone) means no
  /// notice: it is a courtesy, never a reason to fail the connection.
  Future<void> _askPreviousExit(HostLink link, int generation) async {
    try {
      final result = await link.previousExit();
      if (_stale(generation)) return;
      _previousExit = result;
      notifyListeners();
    } on RpcException {
      // No notice.
    } on ConnectionClosedException {
      // No notice.
    }
  }

  /// The host is gone: keep the layout, forget the link.
  void detach() {
    _generation++;
    _heldChanges = null;
    _detachLink();
    terminals.detach();
    agents.detach();
    _runtimes = null;
    _runtimeListError = null;
    _link = null;
    _profiles = null;
    _loading = false;
    notifyListeners();
  }

  void _detachLink() {
    _launches.clear();
    _previewSerial++;
    _previewBusy = null;
    if (_creating case final preview?) {
      _message = preview._lost;
      _creating = null;
    }
    _flushingRemoval = false;
    if (_awaitingForget != null) _message = _unknownRemoval;
    for (final pages in _pages.values) {
      pages._reset(null);
    }
    _pages.clear();
    _checkingPlacement.clear();
    _pendingChecks.clear();
    _failedChecks.clear();
    _notOpened = null;
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    _subscriptions.clear();
  }

  bool _stale(int generation) => _disposed || generation != _generation;

  void _failLoad(String reason) {
    _heldChanges = null;
    _loading = false;
    _loadError = 'Could not load the workbench: $reason';
    notifyListeners();
  }

  void _onSaverChanged() {
    if (!_saver.dirty) {
      _editedPanels.clear();
      _editedWidths.clear();
    }
    notifyListeners();
  }

  Future<WorkbenchSaveResult> _save(Json workbench, int revision) async {
    final link = _link;
    if (link == null) {
      throw RpcException(ErrorCode.internalError, 'the host is gone');
    }
    if (!_listLoaded) {
      // A dirty layout may still be pending when a replacement host starts.
      // Keep it dirty until attach can retry with a matched snapshot.
      throw RpcException(ErrorCode.internalError, 'workbench not loaded');
    }
    final generation = _generation;
    final result = await link.workbenchSave(
      workbench,
      revision,
      hiddenPanels: _hiddenPanels.isEmpty
          ? const []
          : _hiddenPanels.toList(growable: false),
      dismissNotice: _noticeDismissed,
      panelWidths: PanelWidths(
        sidebar: _panelWidths[PanelSide.sidebar],
        sessions: _panelWidths[PanelSide.sessions],
      ),
    );
    if (!_stale(generation) && result.revision > _storedRevision) {
      _storedRevision = result.revision;
      if (_unreadable.isNotEmpty) {
        // Only a successful save containing a tab replaces that copy.
        for (final surface in workbench['surfaces']! as List) {
          _unreadable.remove((surface as Map)['workspace']);
        }
      }
    }
    return result;
  }

  static String _encode(WorkbenchDocument d) => jsonEncode(workbenchToJson(d));

  /// A surface's name for a notice: its workspace's label, or Scratch.
  String _surfaceName(String? workspaceId) {
    if (workspaceId == null) return 'Scratch';
    return workspace(workspaceId)?.label ?? workspaceId;
  }

  /// The chat links of [workspaceId]'s surface (Scratch for null), shown or
  /// not.
  Iterable<AgentLink> chatsOf(String? workspaceId) =>
      _chatLinks(_doc?.surfaces[workspaceId]?.panes);

  /// Every chat link of every surface.
  Iterable<AgentLink> get allChats => _chatLinks(_doc?.panes);

  Iterable<AgentLink> _chatLinks(Iterable<PaneNode>? panes) sync* {
    if (panes == null) return;
    for (final pane in panes) {
      if (pane.kind != agentChatKind) continue;
      final link = agents.linkOf(pane.id);
      if (link != null) yield link;
    }
  }

  /// Request changes between lifecycle updates; transcript batches never fire it.
  Listenable get projectActivity => agents.requests;

  ProjectStatus projectStatus(String? workspaceId) =>
      summarizeChats(chatsOf(workspaceId));

  ProjectStatus hiddenStatus(Iterable<String> workspaceIds) =>
      summarizeChats(workspaceIds.expand(chatsOf), folded: true);

  int get waitingTotal => allChats.fold(0, (n, chat) => n + chat.waitingCount);

  bool get hasWaitingApproval =>
      allChats.any((chat) => chat.folderStatus == FolderAgentStatus.approval);

  /// The Scratch folder the host starts Scratch shells in, or null when the
  /// home directory is not known.
  final String? scratchPath;

  /// The folder of [workspaceId] (Scratch for null) as a warning or the exit
  /// dialog names it: its name, with its path when another workspace or
  /// Scratch has the same name.
  String folderName(String? workspaceId) {
    final name = _surfaceName(workspaceId);
    final path = workspaceId == null
        ? scratchPath
        : workspace(workspaceId)?.path;
    final shared =
        (workspaceId != null && name == 'Scratch') ||
        _workspaces.any((w) => w.id != workspaceId && w.label == name);
    return shared && path != null ? '$name ($path)' : name;
  }

  // --- layout operations --------------------------------------------------

  /// The pane whose view should take the keyboard focus once it is mounted.
  String? _keyboardTarget;
  bool _keyboardScheduled = false;

  void _onTerminals() {
    if (_keyboardTarget != null) _scheduleKeyboardFocus();
  }

  /// The keyboard follows the window's focused pane: [paneId]'s terminal view
  /// takes it after the frame that mounts or reveals the view.
  /// Whether the pending keyboard request came from a click in the pane,
  /// which leaves the keys with a control of the pane that took them.
  bool _keyboardUnlessInPane = false;

  void _wantKeyboard(String? paneId, {bool unlessInPane = false}) {
    _keyboardTarget = paneId;
    _keyboardUnlessInPane = unlessInPane;
    if (paneId != null) _scheduleKeyboardFocus();
  }

  void _scheduleKeyboardFocus() {
    if (_keyboardScheduled || _disposed) return;
    _keyboardScheduled = true;
    try {
      SchedulerBinding.instance
        ..addPostFrameCallback((_) {
          _keyboardScheduled = false;
          _applyKeyboardFocus();
        })
        ..ensureVisualUpdate();
    } on Object {
      _keyboardScheduled = false; // no binding: no view to focus
    }
  }

  void _applyKeyboardFocus() {
    final id = _keyboardTarget;
    if (id == null || _disposed) return;
    final pane = _doc?.pane(id);
    if (pane == null || layout?.focusedPane != id) {
      _keyboardTarget = null;
      return;
    }
    if (pane.kind == agentChatKind) {
      final link = agents.linkOf(id);
      if (link == null || link.promptFocus.context == null) return;
      _keyboardTarget = null;
      if (_keyboardUnlessInPane && _keyboardInPane(id)) return;
      link.promptFocus.requestFocus();
      return;
    }
    if (pane.kind != terminalKind) {
      // A view without keyboard input: the previous terminal lets go.
      _keyboardTarget = null;
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }
    // No link yet: asked again when the terminal controller changes.
    final link = terminals.linkOf(id);
    if (link == null) return;
    _keyboardTarget = null;
    // A click that put the keys in a control of the pane, such as the
    // search field, leaves them there.
    if (_keyboardUnlessInPane && _keyboardInPane(id)) return;
    link.surface.requestFocus();
  }

  /// Whether the primary focus sits inside the view of pane [id].
  static bool _keyboardInPane(String id) {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    final paneKey = Key('pane-$id');
    var inside = false;
    context.visitAncestorElements((e) {
      if (e.widget.key == paneKey) inside = true;
      return !inside;
    });
    return inside;
  }

  /// Installs [d]. The keyboard moves only when the selected surface changed:
  /// a change in a hidden surface leaves it where the user is (design D8).
  void _setLayout(WorkbenchDocument d, {bool refocus = false}) {
    if (_frozen) return;
    final before = _doc;
    final shownBefore = before?.selectedSurface;
    if (before?.selected != d.selected) {
      _navigation++;
      _notOpened = null;
    }
    _doc = d;
    _message = null;
    _saver.change(workbenchToJson(d));
    terminals.sync({
      for (final p in d.panes)
        if (p.kind == terminalKind) p.id,
    });
    _syncAgents(d);
    final shown = d.selectedSurface;
    final touched =
        before?.selected != d.selected || !identical(shown, shownBefore);
    if (touched && (refocus || shown.focusedPane != shownBefore?.focusedPane)) {
      _wantKeyboard(shown.focusedPane);
    }
    notifyListeners();
  }

  bool _commit(WorkbenchResult r, {bool refocus = false}) {
    if (_frozen) return false;
    final d = r.document;
    if (d == null) {
      _message = switch (r.refusal!) {
        LayoutRefusal.paneLimit =>
          'Cannot open another pane: the workbench holds at most $maxPanes '
              'panes.',
        LayoutRefusal.tabPaneLimit =>
          'Cannot add the pane: a tab holds at most $maxPanesPerTab panes.',
        LayoutRefusal.stateTooLarge => 'The view state is too large.',
        LayoutRefusal.nothingToMove => 'There is nothing to move.',
        LayoutRefusal.wrongSurface =>
          'A pane stays in the folder it belongs to.',
        LayoutRefusal.workspaceInUse => 'Close the panes of this folder first.',
        LayoutRefusal.unknownTab ||
        LayoutRefusal.unknownPane ||
        LayoutRefusal.unknownSplit => 'That item is no longer there.',
      };
      notifyListeners();
      return false;
    }
    _setLayout(d, refocus: refocus);
    return true;
  }

  /// Every id in use in the layout.
  Set<String> _usedIds() {
    final used = <String>{};
    void walk(LayoutNode n) {
      used.add(n.id);
      if (n is SplitNode) {
        walk(n.first);
        walk(n.second);
      }
    }

    for (final s in _doc?.surfaces.values ?? const <LayoutDocument>[]) {
      for (final t in s.tabs) {
        used.add(t.id);
        walk(t.root);
      }
    }
    return used;
  }

  /// A new id that no tab, pane or split of the layout has.
  String _fresh(String prefix) {
    final used = _usedIds();
    var id = _newId(prefix);
    while (used.contains(id)) {
      id = _newId(prefix);
    }
    return id;
  }

  void splitPane(String paneId, SplitDirection direction, PaneNode view) {
    final d = _doc;
    if (d == null) return;
    _commit(d.splitPane(paneId, direction, view, splitId: _fresh('s')));
  }

  void _syncAgents(WorkbenchDocument document) => agents.sync(
    document.panes.where(
      (pane) => pane.kind == agentChatKind || pane.kind == ompChildKind,
    ),
  );

  String? _splitOmpChild(String parentId, Json state) {
    final d = _doc;
    final parent = d?.pane(parentId);
    if (d == null || parent?.kind != agentChatKind) return null;
    final pane = PaneNode(
      id: _fresh('p'),
      kind: ompChildKind,
      workspace: parent!.workspace,
      item: null,
      state: state,
    );
    return _commit(
          d.splitPane(
            parentId,
            SplitDirection.horizontal,
            pane,
            splitId: _fresh('s'),
          ),
          refocus: true,
        )
        ? pane.id
        : null;
  }

  /// Moves a pane into a new tab after its source. Nothing is sent to the
  /// host: the pane keeps its id, so its terminal link follows it.
  void movePaneToNewTab(String paneId) {
    final d = _doc;
    if (d == null) return;
    _commit(d.movePaneToNewTab(paneId, newTabId: _fresh('t')), refocus: true);
  }

  /// Whether tab [tabId] can be moved into a split of the active tab: both
  /// are tabs of the selected surface.
  bool canMoveIntoSplit(String tabId) {
    final s = layout;
    return s != null &&
        s.tab(tabId) != null &&
        s.activeTab != null &&
        s.activeTab != tabId;
  }

  void moveTabIntoSplit(String tabId, SplitDirection direction) {
    final d = _doc;
    if (d == null) return;
    _commit(
      d.moveTabIntoSplit(tabId, direction, splitId: _fresh('s')),
      refocus: true,
    );
  }

  // An unrelated start or confirmed close may already be awaiting its
  // host reply. Apply those results only after the removal revision is
  // known, so a late session ID is not lost and no stale save can escape.
  void _onPaneClosed(String id) {
    if (removingProject) {
      (_heldPaneChanges ??= {})[id] = null;
    } else {
      removePane(id);
    }
  }

  void _applyHeldPaneChanges() {
    final changes = _heldPaneChanges;
    if (changes == null || _frozen) return;
    _heldPaneChanges = null;
    var doc = _doc!;
    for (final entry in changes.entries) {
      final state = entry.value;
      final result = state == null
          ? doc.closePane(entry.key)
          : doc.setPaneState(entry.key, state);
      doc = result.document ?? doc;
    }
    if (!identical(doc, _doc)) _setLayout(doc);
  }

  /// Removes one pane from the layout (an ended terminal, or the others of a
  /// confirmed close); a tab's last pane takes the tab with it.
  void removePane(String paneId) {
    final d = _doc;
    if (d == null || d.pane(paneId) == null) return;
    _commit(d.closePane(paneId));
  }

  /// Closes the panes in one layout change; unknown ids are skipped.
  void _closePanes(Iterable<String> paneIds) {
    var d = _doc;
    if (d == null) return;
    for (final id in paneIds) {
      if (d!.pane(id) == null) continue;
      if (d.closePane(id).document case final next?) d = next;
    }
    if (!identical(d, _doc)) _setLayout(d!);
  }

  /// Pane and tab close go through here: panes whose kind warns are named in
  /// one [confirm]ation first (design D9). Cancel changes nothing. On confirm
  /// each view's owner is asked to close in parallel; plain panes go at once.
  Future<void> requestClose(List<String> paneIds, ConfirmClose confirm) async {
    if (_frozen) return;
    // Panes are grouped by owner so each asks once for all of its panes.
    final byCloser = <ViewCloser, List<String>>{};
    for (final id in paneIds) {
      final pane = _doc?.pane(id);
      if (pane == null) continue;
      final closer = viewKindOf(pane.kind)?.closer?.call(this);
      if (closer != null) (byCloser[closer] ??= []).add(id);
    }
    // What each pane holds as it is checked: a confirmation acts on the pane
    // only while it still holds that (C13).
    final checked = <String, Object?>{
      for (final e in byCloser.entries)
        for (final id in e.value) id: e.key.checkedWork(id),
    };
    final reasons = await Future.wait([
      for (final e in byCloser.entries) e.key.warningsFor(e.value),
    ]);
    final warnings = <CloseWarning>[];
    for (final id in paneIds) {
      final pane = _doc?.pane(id);
      if (pane == null) continue;
      for (final r in reasons) {
        final reason = r[id];
        if (reason != null) {
          warnings.add((
            paneId: id,
            title: paneTitle(pane),
            folder: folderName(pane.workspace),
            reason: reason,
          ));
          break;
        }
      }
    }
    if (warnings.isNotEmpty && !await confirm(warnings)) return;
    if (_frozen) return;
    // The dialog may have been open for a while: look at the panes again.
    final plain = <String>[];
    final closes = <Future<void>>[];
    for (final id in paneIds) {
      final pane = _doc?.pane(id);
      if (pane == null) continue;
      final closer = viewKindOf(pane.kind)?.closer?.call(this);
      if (closer != null) {
        // Another shell or run started here meanwhile: left open (C13).
        if (closer.checkedWork(id) != checked[id]) continue;
        closes.add(closer.closeConfirmed(id));
      } else {
        plain.add(id);
      }
    }
    _closePanes(plain);
    await Future.wait(closes);
  }

  /// The ids of every pane in tab [tabId].
  List<String> panesOfTab(String tabId) => [
    for (final p in _doc?.tab(tabId)?.panes ?? const <PaneNode>[]) p.id,
  ];

  static String runtimeLabel(Object? kind) => switch (kind) {
    'codex' => 'Codex',
    'omp' => 'OMP',
    _ => 'Claude Code',
  };

  /// The title a pane shows (and a close warning names).
  String paneTitle(PaneNode pane) {
    final kind = viewKindOf(pane.kind);
    if (kind == null) return 'Unsupported view';
    if (kind.id == terminalKind) {
      final name =
          terminals.linkOf(pane.id)?.profileName ?? pane.state['profileName'];
      return name is String ? '${kind.label} · $name' : kind.label;
    }
    final label = switch (kind.id) {
      agentChatKind => runtimeLabel(
        agents.linkOf(pane.id)?.runtimeKind ?? pane.state['runtimeKind'],
      ),
      ompChildKind => switch (pane.state['ordinal']) {
        final int ordinal when ordinal > 0 => 'Subagent $ordinal',
        _ => kind.label,
      },
      _ => kind.label,
    };
    final workspace = pane.workspace == null
        ? null
        : this.workspace(pane.workspace!);
    return workspace == null ? label : '$label · ${workspace.label}';
  }

  /// A tab is titled by its focused pane.
  String tabTitle(LayoutTabNode tab) {
    final pane = tab.panes.where((p) => p.id == tab.focusedPane);
    return pane.isEmpty ? 'Tab' : paneTitle(pane.first);
  }

  String? get agentsUnavailableReason {
    final hello = _link?.hello;
    if (hello == null) return 'the host is not connected';
    if (!hello.capabilities.contains(Capability.agent)) {
      return 'the host does not support agents';
    }
    return null;
  }

  int get runtimeHostGeneration => _generation;

  String? runtimeDefaultLabel(String kind) {
    final entry = _runtimes?.defaultFor(kind);
    if (entry == null) return null;
    final name = entry.profileName ?? entry.profileId;
    if (name == null) return 'No profile, add one...';
    return entry.available ? name : 'Default missing: $name';
  }

  Future<RuntimeListResult?> refreshRuntimes() async {
    final link = _link;
    if (link == null || agentsUnavailableReason != null) return null;
    final generation = _generation;
    try {
      final result = await link.runtimeList();
      if (_stale(generation)) return null;
      _applyRuntimeList(result);
      return _runtimes;
    } on RpcException catch (e) {
      if (!_stale(generation)) {
        _runtimeListError =
            'Could not list runtime profiles: ${e.message.isEmpty ? e.reason : e.message}';
        _message = _runtimeListError;
        notifyListeners();
      }
      return null;
    } on ConnectionClosedException {
      return null;
    }
  }

  void _applyRuntimeList(RuntimeListResult result) {
    if (result.generation < (_runtimes?.generation ?? 0)) return;
    _runtimes = result;
    if (_message == _runtimeListError) _message = null;
    _runtimeListError = null;
    notifyListeners();
  }

  Future<RuntimeListResult> _runtimeMutation(
    Future<RuntimeListResult> Function(HostLink link) mutate,
  ) async {
    final generation = _generation;
    final result = await mutate(_profileLink());
    if (_stale(generation)) {
      throw ConnectionClosedException(
        const CloseReason(CloseReason.closedLocally),
      );
    }
    _applyRuntimeList(result);
    return result;
  }

  Future<RuntimeProfile> saveRuntimeProfile(
    RuntimeProfile profile, {
    bool makeDefault = false,
  }) async {
    final result = await _runtimeMutation(
      (link) => link.saveRuntimeProfile(profile, makeDefault: makeDefault),
    );
    return result.profiles.firstWhere((entry) => entry.id == profile.id);
  }

  Future<RuntimeListResult> removeRuntimeProfile(String id) =>
      _runtimeMutation((link) => link.removeRuntimeProfile(id));

  Future<RuntimeListResult> setDefaultRuntimeProfile(
    String id,
    String runtimeKind,
  ) => _runtimeMutation(
    (link) => link.setDefaultRuntimeProfile(id, runtimeKind),
  );

  Future<RuntimeListResult> resetRuntimeProfile(String id) =>
      _runtimeMutation((link) => link.resetRuntimeProfile(id));

  Future<RuntimeListResult> setAgentsPermissionLevel(PermissionLevel level) =>
      _runtimeMutation((link) => link.setAgentsPermissionLevel(level));

  String? get codexUnavailableReason {
    final reason = agentsUnavailableReason;
    if (reason != null) return reason;
    try {
      requireCodexCapabilities(_link!.hello.capabilities);
    } on RpcException catch (e) {
      return e.message;
    }
    return null;
  }

  String? get ompUnavailableReason {
    final reason = agentsUnavailableReason;
    if (reason != null) return reason;
    try {
      requireOmpCapabilities(_link!.hello.capabilities);
    } on RpcException catch (e) {
      return e.message;
    }
    return null;
  }

  String? runtimeUnavailableReason(String kind) => switch (kind) {
    'codex' => codexUnavailableReason,
    'omp' => ompUnavailableReason,
    _ => agentsUnavailableReason,
  };

  /// Cover the gap before the host publishes its checking record and the
  /// case where a check RPC failed without a replacement record.
  Availability effectiveAvailability(WorkspaceRecord row) {
    if (!_listLoaded || _pendingChecks.contains(row.id)) {
      return Availability.checking;
    }
    if (_failedChecks.containsKey(row.id) ||
        (row.availability == Availability.available &&
            row.membership == null)) {
      return Availability.unavailable;
    }
    return row.availability;
  }

  /// Only a new process requires a verified folder. Never apply this to input,
  /// stopping a live session, navigation, or Scratch.
  String? launchBlockedReason(String? workspaceId) {
    if (workspaceId == null) return null;
    final row = workspace(workspaceId);
    if (row == null) return 'the workspace was removed';
    return switch (effectiveAvailability(row)) {
      Availability.available => null,
      Availability.checking => 'Waiting for the repository check',
      Availability.unavailable =>
        _failedChecks[workspaceId] ??
            switch (row.reason) {
              ErrorCode.targetUnavailable => 'the folder was not found',
              null || '' => 'the repository was not checked',
              final reason => reason,
            },
    };
  }

  AgentLaunch? _agentBlocker(String workspaceId) {
    final reason = launchBlockedReason(workspaceId);
    if (reason == null) return null;
    if (workspace(workspaceId) == null) return _workspaceGone();
    return AgentLaunch(AgentLaunchKind.unavailable, message: reason);
  }

  Future<AgentLaunch> launchAgent({
    String? profileId,
    bool choose = false,
    String? workspaceId,
    String runtimeKind = 'claude-code',
    RuntimeSelection? selection,
  }) async {
    final reason = runtimeUnavailableReason(runtimeKind);
    final checkedProfile = selection?.checked == true
        ? selection?.profile
        : null;
    final requestedId = selection?.profile.id ?? profileId;
    final link = _link;
    // Fixed before the first wait: a switch meanwhile changes nothing (D8).
    final target = workspaceId ?? _doc?.selected;
    if (reason != null || link == null || _doc == null) {
      return AgentLaunch(AgentLaunchKind.unavailable, message: reason);
    }
    if (_blockLaunch()) {
      return AgentLaunch(AgentLaunchKind.failed, message: _message);
    }
    if (target == null) return const AgentLaunch(AgentLaunchKind.noWorkspace);
    if (_agentBlocker(target) case final blocked?) return blocked;
    final generation = _generation;
    _beginLaunch(target);
    try {
      final list = checkedProfile == null ? await refreshRuntimes() : null;
      if (_stale(generation) || (list == null && checkedProfile == null)) {
        return const AgentLaunch(AgentLaunchKind.failed);
      }
      // The workspace may have gone while the list was asked for: that is
      // reported before any profile choice is offered for it.
      if (_agentBlocker(target) case final blocked?) return blocked;
      if (_blockLaunch()) {
        return AgentLaunch(AgentLaunchKind.failed, message: _message);
      }
      final RuntimeProfile profile;
      if (checkedProfile != null) {
        profile = checkedProfile;
      } else {
        final compatible = list!.profiles.where(
          (p) => p.runtimeKind == runtimeKind,
        );
        final selectedDefault = list.defaultFor(runtimeKind);
        final missing =
            selectedDefault?.available == false &&
            selectedDefault?.profileId != null;
        final name = selectedDefault?.profileName ?? selectedDefault?.profileId;
        final message = missing
            ? 'The default profile $name is missing.'
            : selectedDefault?.reason;
        final wanted =
            requestedId ??
            (selectedDefault?.available == true
                ? selectedDefault?.profileId
                : null);
        final match = compatible.where((p) => p.id == wanted).firstOrNull;
        if (requestedId != null && match == null) {
          final name = selection?.profile.name ?? requestedId;
          return AgentLaunch(
            AgentLaunchKind.failed,
            message:
                '$name is no longer a ${runtimeLabel(runtimeKind)} profile.',
          );
        }
        if (compatible.isEmpty) {
          return AgentLaunch(
            AgentLaunchKind.noProfile,
            message: message,
            workspaceId: target,
            missingDefault: missing,
          );
        }
        if (choose || match == null) {
          final choices = compatible.toList();
          return AgentLaunch(
            AgentLaunchKind.chooseProfile,
            profiles: choices,
            runtimeList: list,
            missingDefault: !choose && missing,
            message: choose ? null : message,
            workspaceId: target,
          );
        }
        profile = match;
      }
      final d = _doc;
      if (d == null) return const AgentLaunch(AgentLaunchKind.failed);
      final pane = PaneNode(
        id: _fresh('p'),
        kind: agentChatKind,
        workspace: target,
        item: _uuid(),
        state: {
          'runtimeName': profile.name,
          if (runtimeKind != 'claude-code') 'runtimeKind': runtimeKind,
        },
      );
      if (!_commit(d.openTab(target, pane, tabId: _fresh('t')))) {
        return AgentLaunch(AgentLaunchKind.failed, message: _message);
      }
      unawaited(
        agents.start(
          pane.id,
          workspaceId: target,
          runtimeName: profile.name,
          runtimeKind: runtimeKind,
          runtimeProfileId: profile.id,
        ),
      );
      return AgentLaunch(AgentLaunchKind.opened, workspaceId: target);
    } finally {
      if (!_stale(generation)) _endLaunch(target);
    }
  }

  // --- terminals ----------------------------------------------------------

  /// Why a terminal cannot be started now, or null.
  String? get terminalsUnavailableReason {
    final hello = _link?.hello;
    if (hello == null) return 'the host is not connected';
    if (!hello.capabilities.contains(Capability.terminal)) {
      return 'the host does not support terminals';
    }
    if (!_hasEngine) return 'the terminal engine did not load';
    return null;
  }

  /// The profiles as the host last listed them, or null before the first
  /// answer.
  ProfileListResult? get profiles => _profiles;

  void _setProfiles(ProfileListResult list) {
    _profiles = list;
    for (final p in list.profiles) {
      _profileNames[p.id] = p.name;
    }
    notifyListeners();
  }

  String profileNameOf(String id) => _profileNames[id] ?? id;

  /// `profile/list`, remembered. Null when the host does not answer.
  Future<ProfileListResult?> refreshProfiles() async {
    final link = _link;
    if (link == null || terminalsUnavailableReason != null) return null;
    final generation = _generation;
    try {
      final list = await link.profileList();
      if (_stale(generation)) return null;
      _setProfiles(list);
      return list;
    } on RpcException {
      return null;
    } on ConnectionClosedException {
      return null;
    }
  }

  /// A fresh id for a profile the user adds.
  String newProfileId() => _newId('profile');

  /// The link for a profile call. Without a host the call fails as on a
  /// closed connection, which the profile dialog reports.
  HostLink _profileLink() =>
      _link ??
      (throw ConnectionClosedException(
        const CloseReason(CloseReason.closedLocally, 'no host is connected'),
      ));

  /// Saves a user profile; throws what the host refuses with.
  Future<ShellProfile> saveProfile(ShellProfile profile) async {
    final saved = await _profileLink().saveProfile(profile);
    await refreshProfiles();
    return saved;
  }

  Future<void> removeProfile(String id) async {
    await _profileLink().removeProfile(id);
    await refreshProfiles();
  }

  Future<void> setDefaultProfile(String id) async {
    await _profileLink().setDefaultProfile(id);
    await refreshProfiles();
  }

  /// The launcher's Terminal entry: opens a new tab holding a terminal pane
  /// with the default profile, or with [profileId], bound to the sidebar
  /// selection at the call, or to [target] when a profile choice passes it
  /// back. [choose] asks for the list instead, for the profile picker.
  /// Nothing starts without a usable profile, and none is substituted.
  Future<TerminalLaunch> launchTerminal({
    String? profileId,
    bool choose = false,
    LaunchTarget? target,
  }) => _launch(profileId: profileId, choose: choose, target: target);

  /// A pane header's split: a terminal beside or below [paneId], bound to
  /// that pane's workspace; the pane itself is untouched. With a host that
  /// refuses the open, the new pane stays with the reason and **Start shell**.
  Future<TerminalLaunch> splitWithTerminal(
    String paneId,
    SplitDirection direction, {
    String? profileId,
    bool choose = false,
  }) => _launch(
    profileId: profileId,
    choose: choose,
    splitOf: paneId,
    direction: direction,
  );

  Future<TerminalLaunch> _launch({
    String? profileId,
    bool choose = false,
    String? splitOf,
    SplitDirection direction = SplitDirection.horizontal,
    LaunchTarget? target,
  }) async {
    final reason = terminalsUnavailableReason;
    final link = _link;
    if (reason != null || link == null || _doc == null) {
      final message = reason == null
          ? 'There is no workbench yet.'
          : 'A terminal cannot be started: $reason.';
      _message = message;
      notifyListeners();
      return TerminalLaunch(TerminalLaunchKind.unavailable, message: message);
    }
    // The surface is fixed before the first wait: the split pane's, else the
    // selection at the call (design D8).
    final LaunchTarget fixed;
    if (splitOf != null) {
      final pane = _doc!.pane(splitOf);
      if (pane == null) {
        return const TerminalLaunch(
          TerminalLaunchKind.failed,
          message: 'That item is no longer there.',
        );
      }
      fixed = (workspace: pane.workspace);
    } else {
      fixed = target ?? (workspace: _doc!.selected);
    }
    if (_blockLaunch()) {
      return TerminalLaunch(TerminalLaunchKind.failed, message: _message);
    }
    if (_terminalBlocker(fixed.workspace) case final blocked?) return blocked;
    final generation = _generation;
    _beginLaunch(fixed.workspace);
    try {
      final ProfileListResult list;
      try {
        list = await link.profileList();
      } on RpcException catch (e) {
        return _launchFailed(e.message.isEmpty ? e.reason : e.message);
      } on ConnectionClosedException {
        return _launchFailed('the host is gone');
      }
      if (_stale(generation)) {
        return const TerminalLaunch(TerminalLaunchKind.failed);
      }
      _setProfiles(list);
      // The workspace may have gone while the list was asked for: that is
      // reported before any profile choice is offered for it.
      if (_terminalBlocker(fixed.workspace) case final blocked?) return blocked;
      if (_blockLaunch()) {
        return TerminalLaunch(TerminalLaunchKind.failed, message: _message);
      }
      if (list.profiles.isEmpty) {
        return const TerminalLaunch(TerminalLaunchKind.noProfile);
      }
      final wanted =
          profileId ?? (list.defaultAvailable ? list.defaultId : null);
      ShellProfile? profile;
      for (final p in list.profiles) {
        if (p.id == wanted) profile = p;
      }
      if (choose || profile == null) {
        return TerminalLaunch(
          TerminalLaunchKind.chooseProfile,
          profiles: list.profiles,
          missingDefault: choose || profileId != null || list.defaultId == null
              ? null
              : profileNameOf(list.defaultId!),
          target: fixed,
        );
      }
      final d = _doc;
      if (d == null || (splitOf != null && d.pane(splitOf) == null)) {
        return const TerminalLaunch(
          TerminalLaunchKind.failed,
          message: 'That item is no longer there.',
        );
      }
      final workspaceId = fixed.workspace;
      final view = PaneNode(
        id: _fresh('p'),
        kind: terminalKind,
        workspace: workspaceId,
        item: _uuid(),
        state: {'profileId': profile.id, 'profileName': profile.name},
      );
      final result = splitOf == null
          ? d.openTab(workspaceId, view, tabId: _fresh('t'))
          : d.splitPane(splitOf, direction, view, splitId: _fresh('s'));
      if (!_commit(result)) {
        return TerminalLaunch(TerminalLaunchKind.failed, message: _message);
      }
      unawaited(
        terminals.start(
          view.id,
          profileId: profile.id,
          profileName: profile.name,
          workspaceId: view.workspace,
        ),
      );
      return const TerminalLaunch(TerminalLaunchKind.opened);
    } finally {
      if (!_stale(generation)) _endLaunch(fixed.workspace);
    }
  }

  TerminalLaunch? _terminalBlocker(String? workspaceId) {
    final reason = launchBlockedReason(workspaceId);
    if (workspaceId == null || reason == null) return null;
    if (workspace(workspaceId) == null) {
      return TerminalLaunch(
        TerminalLaunchKind.failed,
        message: _workspaceGone().message,
      );
    }
    _showMessage(reason);
    return TerminalLaunch(TerminalLaunchKind.unavailable, message: reason);
  }

  /// The workspace a launch started in was removed while it waited: nothing
  /// opens and nothing starts.
  AgentLaunch _workspaceGone() {
    const message = 'The launch failed: its workspace was removed.';
    _message = message;
    notifyListeners();
    return const AgentLaunch(AgentLaunchKind.failed, message: message);
  }

  TerminalLaunch _launchFailed(String reason) {
    final message = 'Could not list the shell profiles: $reason';
    _message = message;
    notifyListeners();
    return TerminalLaunch(TerminalLaunchKind.failed, message: message);
  }

  /// **Start shell** in a restored or ended terminal pane, with [profileId]
  /// (the pane's own, or the default the pane offered because its profile is
  /// gone). The host's current list decides whether it still exists.
  Future<void> startShell(String paneId, String profileId) async {
    final pane = _doc?.pane(paneId);
    if (pane == null ||
        terminalsUnavailableReason != null ||
        _blockLaunch() ||
        _terminalBlocker(pane.workspace) != null) {
      return;
    }
    final list = await refreshProfiles();
    if (list == null ||
        _doc?.pane(paneId) == null ||
        _blockLaunch() ||
        _terminalBlocker(pane.workspace) != null) {
      return;
    }
    ShellProfile? profile;
    for (final p in list.profiles) {
      if (p.id == profileId) profile = p;
    }
    if (profile == null) {
      _message = 'The profile is no longer available.';
      notifyListeners();
      return;
    }
    // A replacement (the offered default) is what the pane restores next.
    final current = _doc?.pane(paneId);
    if (current != null &&
        (current.state['profileId'] != profile.id ||
            current.state['profileName'] != profile.name)) {
      final state = {
        ...current.state,
        'profileId': profile.id,
        'profileName': profile.name,
      };
      if (!_commit(_doc!.setPaneState(paneId, state))) return;
    }
    await terminals.start(
      paneId,
      profileId: profile.id,
      profileName: profile.name,
      workspaceId: pane.workspace,
    );
  }

  void activateTab(String tabId) {
    final d = _doc;
    final at = d?.surfaceOfTab(tabId);
    if (d == null || at == null) return;
    if (d.surface(at.workspace).activeTab == tabId) return;
    _commit(d.activateTab(tabId));
  }

  /// Sessions acts on the exact pane in the still-selected surface. Focusing
  /// a pane activates its tab in the same layout edit.
  void focusSession(String paneId) {
    if (layout?.pane(paneId)?.kind != agentChatKind) return;
    focusPane(paneId);
  }

  void focusPane(String paneId) {
    final d = _doc;
    if (d == null || d.pane(paneId) == null) return;
    if (focusedInSurface(paneId)) {
      // Clicked while the keys went elsewhere.
      _wantKeyboard(paneId, unlessInPane: true);
      return;
    }
    if (_commit(d.focusPane(paneId))) _keyboardUnlessInPane = true;
  }

  void setRatio(String splitId, double ratio) {
    final d = _doc;
    if (d == null) return;
    _commit(d.setRatio(splitId, ratio));
  }

  /// The wide Sessions preference, independent of the folder's tabs.
  bool panelHidden(String? workspaceId) => _hiddenPanels.contains(workspaceId);

  void setPanelHidden(String? workspaceId, bool hidden) {
    final d = _doc;
    if (_frozen ||
        d == null ||
        workspaceId == null ||
        workspace(workspaceId) == null) {
      return;
    }
    final changed = hidden
        ? _hiddenPanels.add(workspaceId)
        : _hiddenPanels.remove(workspaceId);
    if (!changed) return;
    _editedPanels.add(workspaceId);
    _saver.change(workbenchToJson(d));
  }

  /// Gives the keyboard back to the focused pane after a panel over the
  /// centre closes; false when that pane takes no keyboard input.
  bool focusKeyboard() {
    final id = layout?.focusedPane;
    final pane = id == null ? null : _doc?.pane(id);
    if (pane == null ||
        (pane.kind != agentChatKind && pane.kind != terminalKind)) {
      return false;
    }
    // A chat whose composer is not shown (another folder's, waiting for
    // its record, or another pane owns it) has nothing to take the keys.
    if (pane.kind == agentChatKind &&
        agents.linkOf(pane.id)?.promptFocus.context == null) {
      return false;
    }
    _wantKeyboard(id);
    return true;
  }

  /// The width [side] was set to, or null for the window-size default.
  double? panelWidth(PanelSide side) => _panelWidths[side];

  /// Sets [side]'s width, or with null resets it to the default, and saves
  /// it with the workbench. Called once when a drag ends or a key moves an
  /// edge, never during a drag.
  void setPanelWidth(PanelSide side, double? width) {
    final d = _doc;
    if (_frozen || d == null || _panelWidths[side] == width) return;
    _panelWidths[side] = width;
    _editedWidths.add(side);
    notifyListeners();
    _saver.change(workbenchToJson(d));
  }

  void setSidebarCollapsed(bool collapsed) {
    final d = _doc;
    if (d == null || d.sidebarCollapsed == collapsed) return;
    _setLayout(d.setSidebarCollapsed(collapsed));
  }

  /// Opens a view of [kindId] in a new tab of the selected surface, bound to
  /// its workspace; an open item of that surface is focused instead.
  void openView(String kindId) {
    final d = _doc;
    final kind = viewKindOf(kindId);
    if (d == null || kind == null || kind.id == agentChatKind) return;
    final selected = d.selected;
    if (kind.needsWorkspace && selected == null) {
      _message = 'This view needs a workspace. Open a folder first.';
      notifyListeners();
      return;
    }
    if (_blockLaunch()) return;
    _commit(
      d.openOrFocus(
        selected,
        PaneNode(
          id: _fresh('p'),
          kind: kind.id,
          workspace: selected,
          item: kind.needsWorkspace ? selected : null,
          state: const {},
        ),
        tabId: _fresh('t'),
      ),
    );
  }

  /// Sidebar selection: shows the workspace's surface as it was left. No
  /// surface changes, and nothing is stopped or retargeted (design D7).
  void selectWorkspace(String id) {
    final d = _doc;
    if (d == null || _blockLaunch() || workspace(id) == null) return;
    if (d.selected == id) {
      _navigation++;
      dismissNotOpened();
      return;
    }
    _setLayout(d.select(id), refocus: true);
  }

  /// Sidebar Scratch: the surface of views bound to no workspace.
  void selectScratch() {
    final d = _doc;
    if (d == null || _frozen) return;
    if (d.selected == null) {
      _navigation++;
      dismissNotOpened();
      return;
    }
    _setLayout(d.select(null), refocus: true);
  }

  // Count each launch before its first wait. Once committed, the new tab
  // itself blocks removal, including while its host process is starting.
  void _beginLaunch(String? id) {
    if (id == null) return;
    _launches[id] = (_launches[id] ?? 0) + 1;
    notifyListeners();
  }

  void _endLaunch(String? id) {
    if (id == null) return;
    final count = _launches[id]! - 1;
    if (count == 0) {
      _launches.remove(id);
    } else {
      _launches[id] = count;
    }
    notifyListeners();
  }

  bool _blockLaunch() {
    if (removingProject) _showMessage('The project is being removed.');
    return _frozen;
  }

  void _showMessage(String message) {
    _message = message;
    notifyListeners();
  }

  void dismissMessage() {
    _message = null;
    notifyListeners();
  }

  void dismissRestoreNotice() {
    _restoreDismissed = true;
    notifyListeners();
  }

  /// **OK** on the upgrade notice: hidden now, and cleared in the store by
  /// the next save, which this sends (design D6).
  void dismissUpgradeNotice() {
    final d = _doc;
    if (_frozen || _upgradeNotice == null || d == null) return;
    _upgradeNotice = null;
    _noticeDismissed = true;
    _saver.change(workbenchToJson(d));
    notifyListeners();
  }

  /// Retry of a failed layout save.
  void retrySave() => _saver.retry();

  /// Sends pending layout changes before the desktop quits.
  Future<void> flush() => _saver.flush();

  bool _quitting = false;
  bool get _frozen => _quitting || removingProject;

  /// The app is quitting: no layout change is applied or saved from here on,
  /// so the stored layout is the one the quit flushed (design D1).
  void freezeLayout() => _quitting = true;

  /// The quit went back to the exit dialog: the layout is live again.
  void unfreezeLayout() => _quitting = false;

  /// The quit flush (design D1): pending layout and draft saves go out
  /// together and share one 2 s bound.
  Future<void> flushForExit() =>
      Future.wait([_saver.flush(), agents.flushDrafts()]).then<void>((_) {});

  /// `app/quit`, before the connection closes. A host without the `lifecycle`
  /// capability is not asked, and one that does not answer in time or refuses
  /// never holds the quit back.
  Future<void> announceQuit() async {
    final link = _link;
    if (link == null ||
        !link.hello.capabilities.contains(Capability.lifecycle)) {
      return;
    }
    try {
      await link.announceQuit().timeout(const Duration(seconds: 2));
    } on Object {
      // The quit goes on; the next launch shows the previous-exit notice.
    }
  }

  // --- project discovery --------------------------------------------------

  NotOpened? get notOpened => _notOpened;

  void dismissNotOpened() {
    if (_notOpened == null) return;
    _notOpened = null;
    notifyListeners();
  }

  /// Placement only. Actions and branch labels always use the checked record.
  ProjectMembership? displayMembership(WorkspaceRecord row) =>
      _failedChecks.containsKey(row.id)
      ? null
      : row.membership ?? _checkingPlacement[row.id];

  WorkspaceRecord? _repositoryMember(String repository) {
    WorkspaceRecord? newest;
    for (final row in _workspaces) {
      if (row.membership?.repository == repository &&
          !_failedChecks.containsKey(row.id) &&
          (newest == null || row.generation! > newest.generation!)) {
        newest = row;
      }
    }
    return newest;
  }

  /// No RPC until a visible row requests [ProjectPages.load].
  ProjectPages? projectPages(
    String repository, {
    ProjectListKind kind = ProjectListKind.worktrees,
  }) {
    final link = _link;
    if (!_listLoaded || link == null) return null;
    final key = (repository, kind);
    final current = _pages[key];
    if (current != null) return current.generation == null ? null : current;
    final generation = _repositoryMember(repository)?.generation;
    if (generation == null) return null;
    return _pages[key] = ProjectPages._(
      link,
      repository,
      kind,
      generation,
      notifyListeners,
    );
  }

  void _syncRepository(String repository, {required bool checkoutChanged}) {
    if (_pages.isEmpty) return;
    final generation = _repositoryMember(repository)?.generation;
    for (final kind in ProjectListKind.values) {
      final key = (repository, kind);
      final pages = _pages[key];
      if (pages == null) continue;
      // Saved siblings can complete one startup generation at different
      // times. A newly matched row can change even the page boundaries.
      if (pages.generation != generation ||
          (checkoutChanged && kind == ProjectListKind.worktrees)) {
        pages._reset(generation);
        if (_notOpened?.repository == repository) _notOpened = null;
      }
      if (generation == null &&
          !_checkingPlacement.values.any((m) => m.repository == repository)) {
        _pages.remove(key);
      }
    }
  }

  void _syncDiscovery(WorkspaceRecord? before, WorkspaceRecord? after) {
    final previous = before == null ? null : displayMembership(before);
    if (after?.availability == Availability.checking && previous != null) {
      _checkingPlacement[after!.id] = ProjectMembership(
        group: previous.group,
        kind: previous.kind,
        repository: previous.repository,
        checkout: previous.checkout,
        relativePath: previous.relativePath,
      );
    } else if (before != null) {
      _checkingPlacement.remove(before.id);
    }
    final old = previous?.repository;
    final next = after?.membership?.repository;
    if (old != null) {
      _syncRepository(
        old,
        checkoutChanged:
            before?.membership?.checkout != after?.membership?.checkout,
      );
    }
    if (next != null && next != old) {
      _syncRepository(next, checkoutChanged: true);
    }
  }

  /// A saved subfolder verifies its checkout even when that checkout's own
  /// discovery page is off screen. The supplied path is for display only.
  ProjectListEntry? parentEntry(
    ProjectPages pages,
    WorkspaceRecord folder,
    String path,
  ) {
    final member = folder.membership;
    if (member == null ||
        member.kind != ProjectRowKind.folder ||
        effectiveAvailability(folder) != Availability.available ||
        !identical(workspace(folder.id), folder) ||
        pages.kind != ProjectListKind.worktrees ||
        pages.generation != folder.generation ||
        pages.repository != member.repository) {
      return null;
    }
    final entry = ProjectListEntry(
      handle: member.checkout!,
      path: path,
      branch: member.branch,
      commit: member.commit,
      unborn: member.unborn,
    );
    pages._parents[entry] = (folder: folder, version: pages._version);
    return entry;
  }

  /// Only a live, verified checkout may become a selection. The host can
  /// publish a newer generation during the open itself.
  Future<void> openDiscovery(ProjectPages pages, ProjectListEntry entry) async {
    final link = _link;
    final checked = pages.generation;
    if (link == null ||
        _frozen ||
        checked == null ||
        pages.kind != ProjectListKind.worktrees ||
        entry.bare ||
        entry.reason != null ||
        !_currentDiscovery(pages, entry) ||
        _pages[(pages.repository, pages.kind)] != pages) {
      return;
    }
    final saved = entry.savedId;
    if (saved != null) {
      if (workspace(saved) != null) selectWorkspace(saved);
      return;
    }
    final generation = _generation;
    final navigation = ++_navigation;
    final version = pages._version;
    dismissNotOpened();
    try {
      final result = await link.projectOpen(
        ProjectOpenParams(handle: entry.handle, generation: checked),
      );
      if (_stale(generation)) return;
      final row = result.workspace;
      _applyRecord(row, result.cleanupRevision, add: true);
      if (navigation == _navigation && workspace(row.id)?.seq == row.seq) {
        selectWorkspace(row.id);
      } else {
        notifyListeners();
      }
    } on RpcException catch (e) {
      if (_stale(generation)) return;
      final reason = e.message.isEmpty ? e.reason : e.message;
      if (e.reason == ErrorCode.staleGeneration) {
        if (navigation == _navigation) {
          _showMessage('Could not open ${entry.path}: $reason');
        }
        final member = _repositoryMember(pages.repository);
        if (member?.generation == checked) {
          pages._reset(checked);
          pages._error = reason;
          await checkAgain(member!.id);
        }
      } else if (navigation == _navigation) {
        if (e.reason == ErrorCode.workspaceCap) {
          if (version != pages._version) return;
          _notOpened = (
            repository: pages.repository,
            entry: entry,
            reason: savedFolderLimitReason,
          );
          notifyListeners();
        } else {
          _showMessage('Could not open ${entry.path}: $reason');
        }
      }
    } on ConnectionClosedException {
      if (!_stale(generation) && navigation == _navigation) {
        _showMessage('Could not open ${entry.path}: the host is gone.');
      }
    }
  }

  bool _currentDiscovery(ProjectPages pages, ProjectListEntry entry) {
    if (pages._contains(entry)) return true;
    final parent = pages._parents[entry];
    return parent != null &&
        parent.version == pages._version &&
        identical(workspace(parent.folder.id), parent.folder) &&
        effectiveAvailability(parent.folder) == Availability.available;
  }

  // --- worktree creation --------------------------------------------------

  static const _projectChanged = 'The project changed. Check again.';

  String? creationBlocker(String repository) {
    final member = _repositoryMember(repository);
    if (_link == null ||
        member == null ||
        effectiveAvailability(member) != Availability.available) {
      return _projectChanged;
    }
    if (_frozen) return 'The workbench is busy.';
    if (_creating != null) return 'A worktree is already being created.';
    if (_workspaces.length >= 64) return savedFolderLimitReason;
    if (member.membership!.unborn) return 'This branch has no commits yet.';
    return null;
  }

  Future<ProjectListEntry?> defaultBase(
    String repository,
    String? branch,
  ) async {
    final pages = projectPages(repository, kind: ProjectListKind.localBranches);
    return pages?._findTip(branch);
  }

  // Keep at most one read on the wire. The newest edit supersedes every
  // preceding validation, including a completed preview of the same name.
  Future<WorktreePreview> previewWorktree(
    String repository,
    String branch,
  ) async {
    final serial = ++_previewSerial;
    final generation = _repositoryMember(repository)?.generation;
    WorktreePreview invalid(String reason) => WorktreePreview._(
      repository,
      branch,
      serial,
      ProjectPreviewResult(
        generation: generation ?? 0,
        destination: '',
        branchError: reason,
      ),
    );
    if (branch.isEmpty) return invalid('Enter a new branch name.');
    final blocker = creationBlocker(repository);
    if (blocker != null) return invalid(blocker);
    final busy = _previewBusy;
    if (busy != null) await busy.future;
    bool stale() =>
        serial != _previewSerial ||
        _repositoryMember(repository)?.generation != generation;
    if (stale()) return invalid(_projectChanged);
    final gate = _previewBusy = Completer<void>();
    try {
      final result = await _link!.projectPreview(
        ProjectPreviewParams(
          repository: repository,
          generation: generation!,
          branch: branch,
        ),
      );
      if (stale() || result.generation != generation) {
        return invalid(_projectChanged);
      }
      return WorktreePreview._(repository, branch, serial, result);
    } on RpcException catch (e) {
      return invalid(e.message.isEmpty ? e.reason : e.message);
    } on ConnectionClosedException {
      return invalid('The host is gone.');
    } finally {
      if (_previewBusy == gate) _previewBusy = null;
      gate.complete();
    }
  }

  Future<ProjectCreateResult> createWorktree(
    WorktreePreview preview,
    ProjectListEntry base,
  ) async {
    final repository = preview.repository;
    final error =
        preview.branchError ??
        preview.destinationError ??
        creationBlocker(repository);
    final tips = _pages[(repository, ProjectListKind.localBranches)];
    if (error != null ||
        preview._serial != _previewSerial ||
        tips == null ||
        tips.generation != preview.generation ||
        tips._localTips[base] != tips._version) {
      return preview._failure(
        ProjectCreateOutcome.refused,
        error ?? _projectChanged,
      );
    }
    final link = _link!;
    final connection = _generation;
    final navigation = ++_navigation;
    var refused = false;
    _creating = preview;
    notifyListeners();
    ProjectCreateResult lost() =>
        preview._failure(ProjectCreateOutcome.unknown, preview._lost);
    try {
      final result = await link.projectCreate(
        ProjectCreateParams(
          repository: repository,
          generation: preview.generation,
          base: base.handle,
          branch: preview.branch,
          destination: preview.destination,
        ),
      );
      if (_stale(connection)) return lost();
      final opened = result.opened;
      final row = opened?.workspace;
      if (result.generation != preview.generation ||
          result.path != preview.destination ||
          (row != null &&
              (row.membership?.repository != repository ||
                  row.membership?.branch != preview.branch ||
                  row.membership?.kind != ProjectRowKind.worktree))) {
        return preview._failure(
          ProjectCreateOutcome.unknown,
          'The host could not verify the requested worktree. Check again.',
        );
      }
      if (opened != null) {
        _applyRecord(opened.workspace, opened.cleanupRevision, add: true);
        if (navigation == _navigation &&
            workspace(opened.workspace.id)?.seq == opened.workspace.seq) {
          selectWorkspace(opened.workspace.id);
        }
      }
      // The host refreshes after Git exits, which may be after an unknown
      // reply. Its workspace publication invalidates the discovery pages.
      refused = result.outcome == ProjectCreateOutcome.refused;
      return result;
    } on ConnectionClosedException {
      if (!_stale(connection)) _message = preview._lost;
      return lost();
    } on RpcException catch (e) {
      if (_stale(connection)) return lost();
      final reason = e.reason == ErrorCode.workspaceCap
          ? savedFolderLimitReason
          : e.message.isEmpty
          ? e.reason
          : e.message;
      refused = e.reason != ErrorCode.internalError;
      return preview._failure(
        refused ? ProjectCreateOutcome.refused : ProjectCreateOutcome.unknown,
        reason,
      );
    } finally {
      if (!_stale(connection)) {
        _creating = null;
        if (!refused) _previewSerial++;
        notifyListeners();
      }
    }
  }

  // --- workspaces ---------------------------------------------------------

  /// Open folder: the native picker, then `workspace/open`; the folder
  /// becomes the sidebar selection.
  Future<void> openFolder() async {
    final link = _link;
    if (link == null || _doc == null || _frozen) return;
    final generation = _generation;
    final String? path;
    try {
      path = await _picker.pickFolder();
    } on Exception catch (e) {
      if (_stale(generation)) return;
      final reason = e is PlatformException ? e.message ?? e.code : '$e';
      _message = 'Could not open the folder picker: $reason';
      notifyListeners();
      return;
    }
    if (path == null || _stale(generation) || _frozen) return;
    try {
      final result = await link.workspaceOpen(path);
      if (_stale(generation)) return;
      _applyRecord(result.workspace, result.cleanupRevision, add: true);
      selectWorkspace(result.workspace.id);
    } on RpcException catch (e) {
      if (_stale(generation)) return;
      _message = e.reason == ErrorCode.workspaceCap
          ? savedFolderLimitReason
          : 'Could not open $path: ${e.message.isEmpty ? e.reason : e.message}';
      notifyListeners();
    } on ConnectionClosedException {
      if (_stale(generation)) return;
      _message = 'Could not open $path: the host is gone.';
      notifyListeners();
    }
  }

  /// Check again: `project/check`.
  Future<void> checkAgain(String id) async {
    final link = _link;
    if (link == null || !_pendingChecks.add(id)) return;
    final generation = _generation;
    final before = _seq[id];
    notifyListeners();
    try {
      final result = await link.projectCheck(id);
      if (_stale(generation)) return;
      _failedChecks.remove(id);
      _applyRecord(result.workspace, result.cleanupRevision);
    } on RpcException catch (e) {
      if (_stale(generation)) return;
      _message =
          'Could not check the workspace: ${e.message.isEmpty ? e.reason : e.message}';
      if (_seq[id] == before) _failedChecks[id] = _message!;
    } on ConnectionClosedException {
      if (_stale(generation)) return;
      _message = 'Could not check the workspace: the host is gone.';
      _failedChecks[id] = _message!;
    } finally {
      if (!_stale(generation)) {
        _pendingChecks.remove(id);
        if (_failedChecks.containsKey(id)) {
          final repository = workspace(id)?.membership?.repository;
          if (repository != null) {
            _syncRepository(repository, checkoutChanged: true);
          }
        }
        notifyListeners();
      }
    }
  }

  /// A checking row may keep its tree position, never a deletion handle.
  ProjectRemoval? projectRemoval(String id) {
    if (_frozen || _link == null || !_listLoaded || _doc == null) return null;
    return _removalFor(id);
  }

  ProjectRemoval? _removalFor(String id) {
    final root = workspace(id);
    if (_creating != null &&
        _creating!.repository == root?.membership?.repository) {
      return null;
    }
    final group = root?.membership?.group;
    if (group == null) return null;
    final members = <WorkspaceRecord>[];
    final unreadable = <String>{};
    final blockers = <({WorkspaceRecord row, int tabs, int pending})>[];
    for (final row in _workspaces) {
      final member = row.membership ?? _checkingPlacement[row.id];
      if (member?.group != group) continue;
      if (_failedChecks.containsKey(row.id) ||
          row.generation != root!.generation ||
          row.membership == null) {
        return null;
      }
      members.add(row);
      if (_unreadable.containsKey(row.id)) unreadable.add(row.id);
      final tabs = _doc!.surface(row.id).tabs.length;
      final pending = _launches[row.id] ?? 0;
      if (tabs != 0 || pending != 0) {
        blockers.add((row: row, tabs: tabs, pending: pending));
      }
    }
    return ProjectRemoval._(
      _generation,
      List.unmodifiable(members),
      Set.unmodifiable(unreadable),
      List.unmodifiable(blockers),
    );
  }

  bool _stillConfirmed(ProjectRemoval confirmed) {
    final now = _removalFor(confirmed.members.first.id);
    if (now == null ||
        confirmed._connection != _generation ||
        now._group != confirmed._group ||
        now._generation != confirmed._generation ||
        now.members.length != confirmed.members.length ||
        !setEquals(now.unreadable, confirmed.unreadable)) {
      return false;
    }
    for (var i = 0; i < now.members.length; i++) {
      final row = now.members[i];
      final previous = confirmed.members[i];
      if (row.id != previous.id ||
          row.path != previous.path ||
          row.label != previous.label) {
        return false;
      }
    }
    return confirmed.blockers.isEmpty && now.blockers.isEmpty;
  }

  static const _unknownRemoval =
      'Removal could not be confirmed. Restart the host to reload the saved folders.';

  /// Flush with admission closed; only the host's atomic result authorizes
  /// dropping any folder. A lost answer keeps the lock through reconnect.
  Future<void> forgetProject(ProjectRemoval confirmed) async {
    final link = _link;
    if (link == null || _frozen || !_listLoaded) return;
    const changed =
        'The project changed. Check its folders and open tabs before removing it.';
    if (!_stillConfirmed(confirmed)) {
      _showMessage(changed);
      return;
    }
    final generation = _generation;
    _flushingRemoval = true;
    notifyListeners();
    try {
      await _saver.flush();
      if (_stale(generation) || _quitting) return;
      if (_saver.dirty) {
        _message =
            _saver.notice ??
            'Could not save the layout. The project was not removed.';
        return;
      }
      if (!_stillConfirmed(confirmed)) {
        _message = changed;
        return;
      }
      final params = ProjectForgetParams(
        group: confirmed._group,
        generation: confirmed._generation,
        revision: _storedRevision,
        ids: [for (final row in confirmed.members) row.id],
        acknowledgedUnreadable: confirmed.unreadable.toList(growable: false),
      );
      _awaitingForget = confirmed;
      final result = await link.projectForget(params);
      if (_stale(generation)) return;
      final ids = result.removed.toSet();
      if (result.generation != params.generation ||
          ids.length != params.ids.length ||
          !ids.containsAll(params.ids) ||
          result.selected !=
              (ids.contains(selectedWorkspace) ? null : selectedWorkspace)) {
        _message = _unknownRemoval;
        return;
      }
      _awaitingForget = null;
      _storedRevision = result.revision;
      _saver.raiseCounter(result.revision);
      _removed.addAll(ids);
      _workspaces = [
        for (final row in _workspaces)
          if (!ids.contains(row.id)) row,
      ];
      for (final row in confirmed.members) {
        _syncDiscovery(row, null);
        _seq.remove(row.id);
        _cleanupOf.remove(row.id);
        _unreadable.remove(row.id);
      }
      _hiddenPanels.removeAll(ids);
      _editedPanels.removeAll(ids);
      _selectStored(result.selected);
      _message = null;
    } on RpcException catch (e) {
      if (_stale(generation)) return;
      _awaitingForget = null;
      _message = e.reason == ErrorCode.workspaceInUse
          ? 'The project is in use; close its tabs first.'
          : 'Could not remove the project: ${e.message.isEmpty ? e.reason : e.message}';
    } on ConnectionClosedException {
      if (!_stale(generation)) _message = _unknownRemoval;
    } finally {
      if (!_stale(generation)) {
        _flushingRemoval = false;
        _applyHeldPaneChanges();
        notifyListeners();
      }
    }
  }

  void _selectStored(String? selected) {
    if (selected == selectedWorkspace) return;
    _navigation++;
    _notOpened = null;
    _doc = _doc!.select(selected);
    _wantKeyboard(layout!.focusedPane);
  }

  /// The *cleanup unresolved* list limited to [workspaceId].
  CleanupController createCleanupController(String workspaceId) {
    final link = _link;
    if (link == null) throw StateError('no host');
    return CleanupController(link, workspace: workspaceId);
  }

  // --- applying records (design D5) ----------------------------------------

  /// Identity and availability apply only when [record]'s `seq` is above the
  /// last applied for its id and the id is listed ([add] lists a new one);
  /// the cleanup fields apply when [cleanupRevision] is not older than the
  /// last applied for that id. A one-workspace notification therefore never
  /// makes a whole list taken just before it stale for the others.
  void _applyRecord(
    WorkspaceRecord record,
    int cleanupRevision, {
    bool add = false,
  }) {
    final i = _workspaces.indexWhere((w) => w.id == record.id);
    if (i < 0) {
      if (!add || _removed.contains(record.id)) return;
      _workspaces = [..._workspaces, record];
      _syncDiscovery(null, record);
      _seq[record.id] = record.seq;
      _cleanupOf[record.id] = cleanupRevision;
      return;
    }
    final current = _workspaces[i];
    final newer = record.seq > (_seq[record.id] ?? -1);
    final cleanupFresh = cleanupRevision >= (_cleanupOf[record.id] ?? -1);
    if (!newer && !cleanupFresh) return;
    final identity = newer ? record : current;
    final merged = WorkspaceRecord(
      id: current.id,
      path: identity.path,
      label: identity.label,
      identity: identity.identity,
      availability: identity.availability,
      reason: identity.reason,
      seq: identity.seq,
      generation: identity.generation,
      membership: identity.membership,
      cleanup: cleanupFresh ? record.cleanup : current.cleanup,
    );
    if (newer) {
      _seq[record.id] = record.seq;
      _failedChecks.remove(record.id);
    }
    if (cleanupFresh) _cleanupOf[record.id] = cleanupRevision;
    _workspaces = [..._workspaces]..[i] = merged;
    if (newer) _syncDiscovery(current, merged);
  }

  void _onWorkspaceChanged(WorkspaceChanged e) {
    if (_disposed) return;
    if (_heldChanges case final held?) {
      held.add(e);
      return;
    }
    _applyRecord(e.workspace, e.cleanupRevision);
    notifyListeners();
  }

  void _onCleanupState(CleanupState s) {
    if (_disposed) return;
    _reconciling = s.reconciling;
    _unresolvedWorkspaces = s.unresolvedWorkspaces;
    if (s.revision > _latestStateRevision) _latestStateRevision = s.revision;
    notifyListeners();
    if (_listLoaded && s.revision > _listApplied) {
      unawaited(_refreshList());
    }
  }

  /// `workspace/list` again after a newer `cleanup/state` revision: one call
  /// at a time, extra revisions coalesce, results for older revisions drop.
  Future<void> _refreshList() async {
    if (_listing) return;
    _listing = true;
    final generation = _generation;
    try {
      while (_latestStateRevision > _listApplied &&
          _latestStateRevision > _listRequested) {
        _listRequested = _latestStateRevision;
        final link = _link;
        if (link == null) return;
        try {
          final result = await link.workspaceList();
          if (_stale(generation)) return;
          for (final w in result.workspaces) {
            _applyRecord(w, result.cleanupRevision, add: true);
          }
          _listApplied = max(_listApplied, result.cleanupRevision);
          notifyListeners();
        } on RpcException {
          // The next revision asks again.
        } on ConnectionClosedException {
          return;
        }
      }
    } finally {
      _listing = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _detachLink();
    terminals.removeListener(notifyListeners);
    terminals.removeListener(_onTerminals);
    terminals.dispose();
    agents.removeListener(notifyListeners);
    agents.removeListener(_onTerminals);
    agents.dispose();
    _saver.removeListener(_onSaverChanged);
    _saver.dispose();
    super.dispose();
  }
}

/// The text of the upgrade notice the host stored, or null for none
/// (workbench-layout: *The upgrade says where the tabs went*).
String? upgradeNoticeText(Json? notice) {
  if (notice == null) return null;
  final unreadable = notice['unreadable'];
  if (unreadable is String) {
    return 'The saved tabs could not be read: $unreadable. Kumiko opened with '
        'no tabs and kept the old copy.';
  }
  final split = notice['splitTabs'] is int ? notice['splitTabs']! as int : 0;
  final leftOut = notice['leftOut'] is int ? notice['leftOut']! as int : 0;
  final parts = ['Your tabs now belong to their folders.'];
  if (split > 0) {
    parts.add(
      split == 1
          ? '1 tab was split between folders.'
          : '$split tabs were split between folders.',
    );
  }
  if (leftOut > 0) {
    parts.add(
      '${leftOut == 1 ? '1 pane was' : '$leftOut panes were'} left out '
      'because ${leftOut == 1 ? 'its folder is' : 'their folders are'} not '
      'saved. The old copy is kept.',
    );
  } else {
    parts.add('Nothing was closed.');
  }
  return parts.join(' ');
}

/// The Scratch folder under the home directory, as the host builds it from
/// the same variable; null when the home directory is not known.
String? defaultScratchPath() {
  final windows = Platform.isWindows;
  final home = Platform.environment[windows ? 'USERPROFILE' : 'HOME'];
  if (home == null || home.isEmpty) return null;
  final sep = windows ? r'\' : '/';
  final base = home.endsWith(sep) ? home.substring(0, home.length - 1) : home;
  return '$base${sep}Kumiko${sep}scratch';
}
