import 'dart:async';

import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:host_protocol/host_protocol.dart';

import 'agent/agent_pane_view.dart';
import 'agent/runtime_profiles_dialog.dart';
import 'cleanup_controller.dart';
import 'cleanup_list_view.dart';
import 'layout_geometry.dart';
import 'panel_edge.dart';
import 'project_create_dialog.dart';
import 'project_header.dart';
import 'project_sessions.dart';
import 'project_sidebar.dart';
import 'settings/settings_overlay.dart';
import 'terminal/profiles_dialog.dart';
import 'terminal/terminal_pane_view.dart';
import 'theme/focus_outline.dart';
import 'theme/kumiko_theme.dart';
import 'theme/theme_ornament.dart';
import 'theme/windows_caption.dart';
import 'workbench_controller.dart';

const String _openFolderValue = '#open-folder';
const String _terminalValue = '#terminal';
const String _terminalProfileValue = '#terminal-profile';
const String _shellProfilesValue = '#shell-profiles';
const String _agentPrefix = '#agent:';
const String _agentProfileValue = '#agent-profile';
const String _agentSettingsValue = '#agent-settings';

/// The project frame, including the surfaces kept alive behind the selection.
class WorkbenchPage extends StatefulWidget {
  const WorkbenchPage({
    super.key,
    required this.controller,
    this.cleanup,
    this.hostStatus,
    this.restartHost,
    this.windowsCaption,
  });

  final WorkbenchController controller;

  /// The host's whole *cleanup unresolved* list, including entries for
  /// directories that are not (or no longer) workspaces.
  final CleanupController? cleanup;

  /// The app's existing host status surface, shown over a loaded workbench
  /// during disconnect and restart without unmounting Settings.
  final Widget? hostStatus;
  final VoidCallback? restartHost;
  final WindowsSettingsCaption? windowsCaption;

  @override
  State<WorkbenchPage> createState() => _WorkbenchPageState();
}

class _WorkbenchPageState extends State<WorkbenchPage> {
  WorkbenchController get controller => widget.controller;
  CleanupController? get cleanup => widget.cleanup;
  final _creation = GlobalKey<WorktreeDialogHostState>();
  final _settings = GlobalKey<SettingsOverlayState>();
  SettingsDestination? _settingsDestination;
  Completer<RuntimeProfile?>? _settingsResult;
  FocusNode? _returnFocus;
  WindowsSettingsCaption? _ownedCaption;

  WindowsSettingsCaption? get _caption {
    if (defaultTargetPlatform != TargetPlatform.windows) return null;
    return widget.windowsCaption ??
        (_ownedCaption ??= WindowsSettingsCaption());
  }

  // Side panels (ADR 0024). The page owns what D1 needs and nothing saves:
  // the floating side, the live drag and a capacity preview's Sessions
  // toggle. The controller owns the saved widths, visibility and collapse.
  PanelSide? _floating;
  _PanelDrag? _drag;
  int _dragIds = 0;
  bool _previewClosed = false;
  (String?, NotOpened?)? _view;
  PanelLayout? _resting;

  /// The body's width at the last layout; a release uses it.
  double _bodyWidth = 0;
  final _floatGroup = Object();

  /// Where focus was when the current float opened.
  FocusNode? _beforeFloat;
  final _sidebarRail = FocusNode(debugLabel: 'Projects rail');
  final _sessionsRail = FocusNode(debugLabel: 'Sessions rail');

  /// Holds focus for a centre with no pane to take it (an empty folder or a
  /// preview); Tab goes on from it to the centre's actions.
  final _centre = FocusNode(debugLabel: 'centre', skipTraversal: true);

  @override
  void initState() {
    super.initState();
    // Early, so the shortcut runs before the focused terminal view's own key
    // handling, which would otherwise consume it.
    FocusManager.instance.addEarlyKeyEventHandler(_onKey);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
    _sidebarRail.dispose();
    _sessionsRail.dispose();
    _centre.dispose();
    _settingsResult?.complete(null);
    _ownedCaption?.dispose();
    super.dispose();
  }

  void _later(VoidCallback action) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) action();
      });

  /// The centre's focused pane takes the keyboard, else the centre itself.
  void _focusCentre() {
    if (controller.notOpened == null && controller.focusKeyboard()) return;
    _centre.requestFocus();
  }

  /// Closes the floating panel without a rebuild; callers outside build
  /// wrap it in setState.
  void _close(_Then then) {
    final side = _floating;
    if (side == null) return;
    _floating = null;
    if (_drag?.floating ?? false) _drag = null;
    // A drag on another edge holds focus, so Escape still cancels it, and
    // its end restores the focus it found (D8).
    if (_drag != null) return;
    final rail = side == PanelSide.sidebar ? _sidebarRail : _sessionsRail;
    _later(switch (then) {
      _Then.rail => () {
        if (rail.context != null) rail.requestFocus();
      },
      _Then.centre => _focusCentre,
      _Then.outside => () {
        final focused = FocusManager.instance.primaryFocus;
        // A control the click reached (a tab, a terminal) holds focus, or it
        // never left the centre. It was lost only if it sat in the float or
        // on a rail button.
        final lost =
            focused == null ||
            focused is FocusScopeNode ||
            focused.context == null ||
            focused == _sidebarRail ||
            focused == _sessionsRail;
        if (!lost) return;
        final before = _beforeFloat;
        if (before != null &&
            before.context != null &&
            before.canRequestFocus) {
          before.requestFocus();
        } else {
          _focusCentre();
        }
      },
      _Then.choice => () {
        // A hidden tab's pane can still hold focus it can no longer take.
        final focused = FocusManager.instance.primaryFocus;
        if (!_centre.hasFocus || !(focused?.canRequestFocus ?? false)) {
          _focusCentre();
        }
      },
    });
  }

  void _open(PanelSide side) {
    // Opening the other side keeps the focus the first float found.
    if (_floating == null) _beforeFloat = FocusManager.instance.primaryFocus;
    _close(_Then.rail);
    _floating = side;
  }

  void _sidebarRailTap() => setState(() {
    if (_floating == PanelSide.sidebar) return _close(_Then.rail);
    if (controller.document!.sidebarCollapsed &&
        (_resting?.canExpand ?? false)) {
      controller.setSidebarCollapsed(false);
      return;
    }
    _open(PanelSide.sidebar);
  });

  void _sessionsRailTap() => setState(() {
    if (_floating == PanelSide.sessions) return _close(_Then.rail);
    _open(PanelSide.sessions);
  });

  /// Shows or hides Sessions beside the centre: the folder's saved
  /// preference, or a capacity preview's own toggle.
  void _setSessionsHidden(bool hidden) {
    if (controller.notOpened != null) {
      setState(() => _previewClosed = hidden);
    } else {
      controller.setPanelHidden(controller.selectedWorkspace, hidden);
    }
  }

  double _clamped(PanelSide side, double width, {required bool floating}) {
    final resting = _resting;
    return resting == null
        ? width.clamp(PanelLimits.min(side), PanelLimits.max(side))
        : edgeWidth(resting, side, width, floating: floating);
  }

  int _dragStart(PanelSide side, double width, {required bool floating}) {
    final id = ++_dragIds;
    setState(
      () => _drag = _PanelDrag(id, floating, EdgeDrag.start(side, width)),
    );
    return id;
  }

  void _dragUpdate(int id, double asked) {
    final drag = _drag;
    if (drag == null || drag.id != id) return;
    setState(() => drag.edge = drag.edge.moved(asked));
  }

  void _dragCancel(int id) {
    if (_drag?.id != id) return;
    setState(() => _drag = null);
  }

  /// A release writes at most once, worked out from where the pointer let
  /// go and the window as it is now: a width when it moved the edge, or far
  /// below the minimum a collapse by presentation that leaves the saved
  /// width as it was.
  void _dragEnd(int id, double asked) {
    final drag = _drag;
    if (drag == null || drag.id != id) return;
    final edge = drag.edge.moved(asked);
    final side = edge.side;
    final release = edge.release(
      bodyWidth: _bodyWidth,
      sidebarWidth: controller.panelWidth(PanelSide.sidebar),
      sessionsWidth: controller.panelWidth(PanelSide.sessions),
      sidebarCollapsed: controller.document?.sidebarCollapsed ?? false,
      sessions: _sessionsState,
      floating: drag.floating,
    );
    setState(() {
      _drag = null;
      if (release.width case final width?) {
        // A drag that leaves the edge where it was saves nothing, so a
        // width the window squeezed stays saved (D6).
        controller.setPanelWidth(side, width);
      } else if (!release.collapses) {
        return;
      } else if (drag.floating) {
        _close(_Then.rail);
      } else if (side == PanelSide.sidebar) {
        controller.setSidebarCollapsed(true);
      } else {
        _setSessionsHidden(true);
      }
    });
  }

  Future<RuntimeProfile?> _openSettings(SettingsDestination destination) {
    if (controller.layout == null || _settingsDestination != null) {
      return Future.value();
    }
    _returnFocus = FocusManager.instance.primaryFocus;
    final result = _settingsResult = Completer<RuntimeProfile?>();
    setState(() => _settingsDestination = destination);
    _caption?.setActive(true);
    return result.future;
  }

  void _closeSettings(RuntimeProfile? profile) {
    final result = _settingsResult;
    final focus = _returnFocus;
    _settingsResult = null;
    _returnFocus = null;
    setState(() => _settingsDestination = null);
    _caption?.setActive(false);
    result?.complete(profile);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _settingsDestination == null &&
          focus?.context != null &&
          focus!.canRequestFocus &&
          ModalRoute.of(context)?.isCurrent != false) {
        focus.requestFocus();
      }
    });
  }

  Widget _edge(
    PanelSide side,
    double width, {
    required bool floating,
    required PanelLayout limits,
  }) {
    final drag = _drag;
    final dragging = drag?.side == side && drag?.floating == floating;
    return PanelEdge(
      key: ValueKey((side, floating)),
      side: side,
      width: width,
      // The live layout during a drag, so the tip's maximum is the stop.
      max: limits.edgeMax(side, floating: floating),
      pastCollapse: dragging && drag!.pastCollapse,
      releaseLabel:
          floating || controller.notOpened != null && side == PanelSide.sessions
          ? 'Release to close ${side == PanelSide.sidebar ? 'Projects' : 'Sessions'}'
          : side == PanelSide.sidebar
          ? 'Release to collapse Projects'
          : 'Release to hide Sessions',
      onDragStart: () => _dragStart(side, width, floating: floating),
      onDragUpdate: _dragUpdate,
      onDragEnd: _dragEnd,
      onDragCancel: _dragCancel,
      onKey: (key) {
        final keyed = edgeKey(
          key,
          side: side,
          floating: floating,
          bodyWidth: _bodyWidth,
          sidebarWidth: controller.panelWidth(PanelSide.sidebar),
          sessionsWidth: controller.panelWidth(PanelSide.sessions),
          sidebarCollapsed: controller.document?.sidebarCollapsed ?? false,
          sessions: _sessionsState,
        );
        if (keyed.changes) controller.setPanelWidth(side, keyed.width);
      },
    );
  }

  void _toggleSettings() {
    if (_settingsDestination == null) {
      unawaited(_openSettings(const SettingsDestination()));
    } else {
      unawaited(_settings.currentState?.requestClose());
    }
  }

  /// Global chords run before the focused pane, but never above a modal.
  KeyEventResult _onKey(KeyEvent event) {
    // Escape closes a floating panel wherever focus is, unless a drag is
    // active: then the dragged edge has focus and cancels the drag (D8).
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _floating != null &&
        _drag == null &&
        _settingsDestination == null &&
        ModalRoute.of(context)?.isCurrent != false &&
        _creation.currentState?.modal != true) {
      setState(() => _close(_Then.rail));
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent ||
        controller.layout == null ||
        ModalRoute.of(context)?.isCurrent == false ||
        _creation.currentState?.modal == true) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    final modifier =
        !keyboard.isAltPressed &&
        (mac
            ? keyboard.isMetaPressed && !keyboard.isControlPressed
            : keyboard.isControlPressed && !keyboard.isMetaPressed);
    if (!modifier) return KeyEventResult.ignored;
    final settings =
        event.logicalKey == LogicalKeyboardKey.comma &&
        !keyboard.isShiftPressed;
    final terminal =
        event.logicalKey == LogicalKeyboardKey.keyT &&
        keyboard.isShiftPressed != mac;
    if (!settings && !terminal) return KeyEventResult.ignored;
    // During a drag neither chord acts: Settings or a new terminal would
    // take focus from the edge, and Escape could no longer cancel the drag
    // (D8).
    if (_drag != null) return KeyEventResult.handled;
    if (settings) {
      _toggleSettings();
      return KeyEventResult.handled;
    }
    if (_settingsDestination != null) {
      return KeyEventResult.ignored;
    }
    // A worktree refused at capacity has no launch target. Do not send the
    // chord to the previously active folder behind the capacity notice.
    if (controller.notOpened == null) {
      unawaited(launchTerminalFlow(context, controller));
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    return Scaffold(
      body: WorktreeDialogHost(
        key: _creation,
        controller: controller,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final document = controller.document;
            if (document == null) {
              final error = controller.loadError;
              return Center(
                child: error != null
                    ? Text(error)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox.square(
                            dimension: tokens.spacing.xl,
                            child: CircularProgressIndicator(
                              strokeWidth: tokens.spacing.tight,
                            ),
                          ),
                          SizedBox(width: tokens.spacing.md),
                          const Flexible(
                            child: Text('Loading the workbench...'),
                          ),
                        ],
                      ),
              );
            }
            final settings = _settingsDestination;
            return Stack(
              fit: StackFit.expand,
              children: [
                ExcludeFocus(
                  excluding: settings != null,
                  child: ExcludeSemantics(
                    excluding: settings != null,
                    child: Column(
                      children: [
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ExcludeFocus(
                                excluding: settings != null,
                                child: ExcludeSemantics(
                                  excluding: settings != null,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Offstage(
                                        offstage: widget.hostStatus != null,
                                        child: ExcludeFocus(
                                          excluding: widget.hostStatus != null,
                                          child: Column(
                                            children: [
                                              ..._notices(context),
                                              Expanded(
                                                child: LayoutBuilder(
                                                  builder: (context, bounds) {
                                                    final resting = _resolve(
                                                      document,
                                                      bounds.maxWidth,
                                                    );
                                                    _bodyWidth =
                                                        bounds.maxWidth;
                                                    final drag = _drag;
                                                    final layout =
                                                        drag != null &&
                                                            !drag.floating
                                                        ? drag.edge.layout(
                                                            bodyWidth:
                                                                bounds.maxWidth,
                                                            sidebarWidth:
                                                                controller
                                                                    .panelWidth(
                                                                      PanelSide
                                                                          .sidebar,
                                                                    ),
                                                            sessionsWidth:
                                                                controller
                                                                    .panelWidth(
                                                                      PanelSide
                                                                          .sessions,
                                                                    ),
                                                            sidebarCollapsed:
                                                                document
                                                                    .sidebarCollapsed,
                                                            sessions:
                                                                _sessionsState,
                                                          )
                                                        : resting;
                                                    final floating = _floating;
                                                    // The centre's ancestor chain never changes when a
                                                    // panel moves between beside, rail and floating; only
                                                    // siblings and later stack children change (C1, ADR
                                                    // 0024). Terminals and chats keep their state.
                                                    return Stack(
                                                      fit: StackFit.expand,
                                                      children: [
                                                        Row(
                                                          children: [
                                                            TapRegion(
                                                              groupId:
                                                                  _floatGroup,
                                                              child: keepsTextFocus(
                                                                enabled:
                                                                    layout
                                                                        .sidebar !=
                                                                    PanelPresentation
                                                                        .beside,
                                                                child: ProjectSidebar(
                                                                  controller:
                                                                      controller,
                                                                  rail:
                                                                      layout
                                                                          .sidebar !=
                                                                      PanelPresentation
                                                                          .beside,
                                                                  width: layout
                                                                      .sidebarWidth,
                                                                  onRail:
                                                                      _sidebarRailTap,
                                                                  railFocus:
                                                                      _sidebarRail,
                                                                  railSelected:
                                                                      floating ==
                                                                      PanelSide
                                                                          .sidebar,
                                                                  edge:
                                                                      layout.sidebar ==
                                                                          PanelPresentation
                                                                              .beside
                                                                      ? _edge(
                                                                          PanelSide
                                                                              .sidebar,
                                                                          layout
                                                                              .sidebarWidth,
                                                                          floating:
                                                                              false,
                                                                          limits:
                                                                              layout,
                                                                        )
                                                                      : null,
                                                                ),
                                                              ),
                                                            ),
                                                            Expanded(
                                                              child: ProjectSessions(
                                                                controller:
                                                                    controller,
                                                                presentation:
                                                                    layout
                                                                        .sessions,
                                                                width: layout
                                                                    .sessionsWidth,
                                                                onRail:
                                                                    _sessionsRailTap,
                                                                railFocus:
                                                                    _sessionsRail,
                                                                railSelected:
                                                                    floating ==
                                                                    PanelSide
                                                                        .sessions,
                                                                railGroup:
                                                                    _floatGroup,
                                                                hide: () =>
                                                                    _setSessionsHidden(
                                                                      true,
                                                                    ),
                                                                restore:
                                                                    resting.sessions ==
                                                                            PanelPresentation.absent &&
                                                                        _sessionsState !=
                                                                            SessionsState.unavailable
                                                                    ? () => _setSessionsHidden(
                                                                        false,
                                                                      )
                                                                    : null,
                                                                edge:
                                                                    layout.sessions ==
                                                                        PanelPresentation
                                                                            .beside
                                                                    ? _edge(
                                                                        PanelSide
                                                                            .sessions,
                                                                        layout
                                                                            .sessionsWidth,
                                                                        floating:
                                                                            false,
                                                                        limits:
                                                                            layout,
                                                                      )
                                                                    : null,
                                                                // Tab from the centre node goes on to
                                                                // the centre's own controls.
                                                                child: FocusTraversalGroup(
                                                                  child: Focus(
                                                                    focusNode:
                                                                        _centre,
                                                                    child: _CentralArea(
                                                                      controller:
                                                                          controller,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        if (floating != null)
                                                          _float(
                                                            floating,
                                                            layout,
                                                            resting,
                                                          ),
                                                      ],
                                                    );
                                                  },
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      ?widget.hostStatus,
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        _StatusBar(
                          controller: controller,
                          cleanup: settings == null ? cleanup : null,
                          onSettings: _toggleSettings,
                        ),
                      ],
                    ),
                  ),
                ),
                if (settings != null)
                  SettingsOverlay(
                    key: _settings,
                    controller: controller,
                    destination: settings,
                    windowsCaption: _caption,
                    restartHost: widget.restartHost,
                    recovery: cleanup,
                    cleanupAction: () => _cleanupStatus(context, cleanup),
                    onClose: _closeSettings,
                    onStartProfile: (profile, workspace) => unawaited(
                      launchAgentFlow(
                        context,
                        controller,
                        workspaceId: workspace,
                        runtimeKind: profile.runtimeKind,
                        selection: (profile: profile, checked: false),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  SessionsState _sessionsState = SessionsState.unavailable;

  /// Applies D1 to the body width; with [side], as during a drag of that
  /// side to [width]. Without one it also closes a float or drops a drag
  /// whose presentation went away (D4, D7).
  PanelLayout _resolve(WorkbenchDocument document, double bodyWidth) {
    {
      final view = (controller.selectedWorkspace, controller.notOpened);
      if (view != _view) {
        final first = _view == null;
        _view = view;
        _previewClosed = false;
        if (!first) _close(_Then.choice);
      }
      final (folder, preview) = view;
      _sessionsState = folder == null && preview == null
          ? SessionsState.unavailable
          : (preview != null ? _previewClosed : controller.panelHidden(folder))
          ? SessionsState.hidden
          : SessionsState.shown;
    }
    final layout = resolvePanels(
      bodyWidth: bodyWidth,
      sidebarWidth: controller.panelWidth(PanelSide.sidebar),
      sessionsWidth: controller.panelWidth(PanelSide.sessions),
      sidebarCollapsed: document.sidebarCollapsed,
      sessions: _sessionsState,
    );
    _resting = layout;
    if (_floating case final floating?) {
      if (layout.presentation(floating) != PanelPresentation.rail) {
        _close(_Then.centre);
      } else if (floating == PanelSide.sidebar &&
          document.sidebarCollapsed &&
          layout.canExpand) {
        _close(_Then.rail);
      }
    }
    if (_drag case final drag?) {
      final still = drag.floating
          ? _floating == drag.side
          : layout.presentation(drag.side) == PanelPresentation.beside;
      if (!still) _drag = null;
    }
    return layout;
  }

  /// The floating panel: a later child of the body stack, over the centre
  /// beside its rail.
  Widget _float(PanelSide side, PanelLayout layout, PanelLayout resting) {
    final drag = _drag;
    final width = drag != null && drag.floating && drag.side == side
        ? _clamped(side, drag.edge.asked, floating: true)
        : resting.floatWidth(side);
    final edge = _edge(side, width, floating: true, limits: resting);
    return Positioned(
      key: const Key('panel-float'),
      top: 0,
      bottom: 0,
      left: side == PanelSide.sidebar ? layout.sidebarWidth : null,
      right: side == PanelSide.sessions ? layout.sessionsWidth : null,
      width: width,
      child: TapRegion(
        groupId: _floatGroup,
        onTapOutside: (_) => setState(() => _close(_Then.outside)),
        child: keepsTextFocus(
          child: Material(
            elevation: KumikoTheme.of(context).spacing.sm,
            child: side == PanelSide.sidebar
                ? ProjectSidebar(
                    controller: controller,
                    rail: false,
                    width: width,
                    onCollapse: () => setState(() => _close(_Then.rail)),
                    onChosen: () => setState(() => _close(_Then.choice)),
                    edge: edge,
                  )
                : SessionsPanel(
                    controller: controller,
                    width: width,
                    hide: null,
                    edge: edge,
                    onChosen: () => setState(() => _close(_Then.choice)),
                  ),
          ),
        ),
      ),
    );
  }

  List<Widget> _notices(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final saver = controller.saver;
    return [
      if (controller.reconciling)
        _Banner(
          color: scheme.secondaryContainer,
          text: 'Cleaning up after the previous session...',
        ),
      if (controller.previousExitNoticeVisible)
        PreviousExitNotice(
          key: const Key('previous-exit'),
          unresolvedWorkspaces: controller.unresolvedWorkspaces,
          onDismiss: controller.dismissPreviousExit,
          onShowCleanupList: cleanup == null
              ? null
              : () => showDialog<void>(
                  context: context,
                  builder: (_) => _CleanupDialog.shared(cleanup!),
                ),
        ),
      if (controller.upgradeNotice case final notice?)
        _Banner(
          key: const Key('upgrade-notice'),
          color: scheme.tertiaryContainer,
          text: notice,
          actions: [
            TextButton(
              key: const Key('upgrade-notice-ok'),
              onPressed: controller.dismissUpgradeNotice,
              child: const Text('OK'),
            ),
          ],
        ),
      if (controller.restoreNotice case final notice?)
        _Banner(
          key: const Key('restore-notice'),
          color: scheme.tertiaryContainer,
          text: notice,
          actions: [
            IconButton(
              tooltip: 'Dismiss',
              icon: const Icon(Icons.close),
              onPressed: controller.dismissRestoreNotice,
            ),
          ],
        ),
      // Shown until a save succeeds, through later changes and Retry.
      if (saver.notice case final notice?)
        _Banner(
          color: scheme.errorContainer,
          text: notice,
          actions: [
            TextButton(
              key: const Key('retry-save'),
              onPressed: controller.retrySave,
              child: const Text('Retry'),
            ),
          ],
        ),
      if (controller.message case final message?)
        _Banner(
          color: scheme.errorContainer,
          text: message,
          actions: [
            IconButton(
              tooltip: 'Dismiss',
              icon: const Icon(Icons.close),
              onPressed: controller.dismissMessage,
            ),
          ],
        ),
    ];
  }
}

class _Banner extends StatefulWidget {
  const _Banner({
    super.key,
    required this.color,
    required this.text,
    this.actions = const [],
  });

  final Color color;
  final String text;
  final List<Widget> actions;

  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: widget.color,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: KumikoTheme.of(context).spacing.md,
          vertical: KumikoTheme.of(context).spacing.xs,
        ),
        // A long notice (one line per unreadable folder) scrolls within a
        // quarter of the window, so the workbench and the actions stay on
        // screen.
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight:
                MediaQuery.sizeOf(context).height *
                LayoutGeometry.noticeHeightShare,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Scrollbar(
                  controller: _scroll,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    child: Text(widget.text),
                  ),
                ),
              ),
              ...widget.actions,
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.controller,
    required this.cleanup,
    required this.onSettings,
  });

  final WorkbenchController controller;
  final CleanupController? cleanup;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final hello = controller.hello;
    final cleanup = this.cleanup;
    final tokens = KumikoTheme.of(context);
    final space = tokens.spacing;
    final wide =
        MediaQuery.sizeOf(context).width >= LayoutGeometry.statusBarWide;
    final selected = controller.selectedWorkspace;
    final path = wide
        ? controller.notOpened?.entry.path ??
              (selected == null
                  ? controller.scratchPath
                  : controller.workspace(selected)?.path)
        : null;
    final style = tokens.typography.material.labelSmall!.copyWith(
      color: tokens.text.muted,
    );
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: space.inline,
        vertical: space.xs,
      ),
      decoration: BoxDecoration(
        color: tokens.surfaces.sunken,
        border: Border(top: BorderSide(color: tokens.edges.subtle)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.circle,
            size: space.sm,
            color: hello == null
                ? tokens.status.error.foreground
                : tokens.status.ok.foreground,
          ),
          SizedBox(width: space.rowInset),
          Flexible(
            child: Text(
              hello == null ? 'Host disconnected' : 'Host connected',
              style: style,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (path != null) ...[
            SizedBox(width: space.indent),
            Icon(
              Icons.folder_outlined,
              size: space.indent,
              color: tokens.text.muted,
            ),
            SizedBox(width: space.rowInset),
            Expanded(
              flex: 2,
              child: Tooltip(
                message: path,
                child: Text(
                  path,
                  style: style,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          if (wide && hello != null) ...[
            SizedBox(width: space.indent),
            Expanded(
              child: Text(
                'Protocol version ${hello.version}, host ${hello.hostVersion}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
          ],
          IconButton(
            key: const Key('open-settings'),
            tooltip: 'Settings',
            style: _compactButton,
            icon: Icon(Icons.settings_outlined, size: space.icon),
            onPressed: onSettings,
          ),
          // Always reachable, also with the sidebar collapsed and for
          // entries no workspace badge leads to.
          if (cleanup != null)
            Flexible(
              child: ListenableBuilder(
                listenable: cleanup,
                builder: (context, _) =>
                    _cleanupStatus(context, cleanup) ?? const SizedBox.shrink(),
              ),
            ),
        ],
      ),
    );
  }
}

Widget? _cleanupStatus(BuildContext context, CleanupController? cleanup) {
  if (cleanup == null || cleanup.unresolvedWorkspaces == 0) return null;
  final workspaces = cleanup.unresolvedWorkspaces;
  final units = cleanup.unresolvedUnits;
  return TextButton(
    key: const Key('cleanup-all'),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (_) => _CleanupDialog.shared(cleanup),
    ),
    child: Text(
      'Cleanup unresolved: $workspaces '
      '${workspaces == 1 ? 'workspace' : 'workspaces'}, '
      '$units ${units == 1 ? 'unit' : 'units'}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

/// Opens the *cleanup unresolved* list filtered to one workspace.
Future<void> showCleanupList(
  BuildContext context,
  WorkbenchController controller,
  String workspaceId,
) => showDialog<void>(
  context: context,
  builder: (_) => _CleanupDialog(
    create: () => controller.createCleanupController(workspaceId),
  ),
);

/// The cleanup list in a dialog: a list of its own (filtered to one
/// workspace, disposed with the dialog) or the host's shared whole list.
class _CleanupDialog extends StatefulWidget {
  const _CleanupDialog({required this.create}) : shared = null;

  const _CleanupDialog.shared(this.shared) : create = null;

  final CleanupController Function()? create;
  final CleanupController? shared;

  @override
  State<_CleanupDialog> createState() => _CleanupDialogState();
}

class _CleanupDialogState extends State<_CleanupDialog> {
  late final CleanupController _cleanup = widget.shared ?? widget.create!();

  @override
  void dispose() {
    if (widget.shared == null) _cleanup.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: LayoutGeometry.cleanupWidth,
        height: LayoutGeometry.cleanupHeight,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(KumikoTheme.of(context).spacing.md),
                    child: Text(
                      'Unresolved cleanup',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
            Expanded(child: CleanupListView(controller: _cleanup)),
          ],
        ),
      ),
    );
  }
}

// --- central area ------------------------------------------------------------

/// The key combination for New terminal, as shown on the button.
String newTerminalShortcutLabel() =>
    defaultTargetPlatform == TargetPlatform.macOS ? 'Cmd+T' : 'Ctrl+Shift+T';

/// The workbench page's context, which outlives the button a launch or a
/// close started from: the empty state and a tab leave on a switch, and the
/// prompts they asked for must still appear (design D8).
BuildContext workbenchContextOf(BuildContext context) =>
    context.findAncestorStateOfType<_WorkbenchPageState>()?.context ?? context;

/// Opens a Settings deep link instead of covering the workbench with a route.
Future<RuntimeProfile?> openAgentSettings(
  BuildContext context, {
  String? profileId,
  String? newKind,
  bool makeDefault = false,
}) {
  final page =
      context is StatefulElement && context.state is _WorkbenchPageState
      ? context.state as _WorkbenchPageState
      : context.findAncestorStateOfType<_WorkbenchPageState>();
  return page?._openSettings(
        SettingsDestination(
          profileId: profileId,
          newKind: newKind,
          makeDefault: makeDefault,
        ),
      ) ??
      Future.value();
}

/// Runs a terminal launch (the launcher, New terminal, the shortcut, or a
/// pane's split) and the prompts it may need: a profile to choose, or none
/// to add. The surface is fixed by the first call and carried through the
/// profile choice (design D8).
Future<void> launchTerminalFlow(
  BuildContext context,
  WorkbenchController controller, {
  String? splitOf,
  SplitDirection direction = SplitDirection.horizontal,
  bool choose = false,
  String? profileId,
  LaunchTarget? target,
}) async {
  context = workbenchContextOf(context);
  final result = splitOf == null
      ? await controller.launchTerminal(
          profileId: profileId,
          choose: choose,
          target: target,
        )
      : await controller.splitWithTerminal(
          splitOf,
          direction,
          profileId: profileId,
          choose: choose,
        );
  if (!context.mounted) return;
  switch (result.kind) {
    case TerminalLaunchKind.opened ||
        TerminalLaunchKind.unavailable ||
        TerminalLaunchKind.failed:
      break;
    case TerminalLaunchKind.chooseProfile:
      final chosen = await showProfilePicker(
        context,
        result.profiles,
        missingDefault: result.missingDefault,
      );
      if (chosen != null && context.mounted) {
        await launchTerminalFlow(
          context,
          controller,
          splitOf: splitOf,
          direction: direction,
          profileId: chosen,
          target: result.target,
        );
      }
    case TerminalLaunchKind.noProfile:
      if (await showNoProfilePrompt(context) && context.mounted) {
        await showProfilesDialog(context, controller, startWithNew: true);
      }
  }
}

/// Closes [paneIds]; terminals that are running are confirmed first.
Future<void> _closePanes(
  BuildContext context,
  WorkbenchController controller,
  List<String> paneIds,
) {
  final page = workbenchContextOf(context);
  return controller.requestClose(paneIds, (warnings) async {
    if (!page.mounted) return false;
    return showCloseWarning(page, warnings);
  });
}

/// The tab strip over the active tab's pane tree, or the empty state.
class _CentralArea extends StatelessWidget {
  const _CentralArea({required this.controller});

  final WorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final document = controller.document!;
    final preview = controller.notOpened;
    final active = preview == null ? document.selectedSurface.active : null;
    final id = document.selected;
    final row = id == null ? null : controller.workspace(id);
    final tokens = KumikoTheme.of(context);
    return Column(
      key: const Key('central-area'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProjectHeader(controller: controller),
        if (preview != null)
          _Banner(
            color: tokens.surfaces.attention,
            text: preview.reason,
            actions: [
              IconButton(
                tooltip: 'Dismiss',
                icon: const Icon(Icons.close),
                onPressed: controller.dismissNotOpened,
              ),
            ],
          )
        else ...[
          if (row != null &&
              controller.effectiveAvailability(row) == Availability.unavailable)
            _Banner(
              color: tokens.status.error.background,
              text: row.reason == ErrorCode.targetUnavailable
                  ? "Kumiko can't find this folder. ${row.path}. Your tabs and chats are kept."
                  : "Kumiko couldn't check this folder's repository. ${controller.launchBlockedReason(row.id)}",
              actions: [
                OutlinedButton.icon(
                  key: Key('header-check-${row.id}'),
                  onPressed: () => controller.checkAgain(row.id),
                  icon: Icon(Icons.refresh, size: tokens.spacing.indent),
                  label: const Text('Check again'),
                ),
              ],
            ),
          _TabStrip(controller: controller),
        ],
        Expanded(
          // Every tab of every surface stays mounted, only the selected
          // surface's active one shown: a terminal or chat keeps its scroll,
          // selection and search while its tab or folder is out of view
          // (design D7). The empty state covers them when the selected
          // surface has no tab.
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (final surface in document.surfaces.values)
                for (final t in surface.tabs)
                  KeyedSubtree(
                    key: ValueKey('tab-body-${t.id}'),
                    child: Offstage(
                      offstage: t.id != active?.id,
                      child: TickerMode(
                        enabled: t.id == active?.id,
                        child: ExcludeFocus(
                          excluding: t.id != active?.id,
                          child: _NodeView(controller, t.root),
                        ),
                      ),
                    ),
                  ),
              if (preview != null)
                const _NotOpened()
              else if (active == null)
                _EmptyState(controller: controller),
            ],
          ),
        ),
      ],
    );
  }
}

class _TabStrip extends StatelessWidget {
  const _TabStrip({required this.controller});

  final WorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    final layout = controller.layout!;
    final selected = controller.selectedWorkspace;
    final blocked = controller.launchBlockedReason(selected);
    final reason = blocked ?? controller.terminalsUnavailableReason;
    final suffix = reason == null ? '' : ' ($reason)';
    return Material(
      color: tokens.surfaces.sunken,
      child: SizedBox(
        key: const Key('tab-strip'),
        height: LayoutGeometry.tabStrip,
        child: LayoutBuilder(
          builder: (context, bounds) => Row(
            children: [
              Flexible(
                child: SingleChildScrollView(
                  // Each surface keeps its own scroll position, so a short
                  // strip never clamps a long one's.
                  key: PageStorageKey<String?>(selected),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final t in layout.tabs)
                        _TabChip(
                          controller: controller,
                          tab: t,
                          active: t.id == layout.activeTab,
                        ),
                    ],
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: bounds.maxWidth),
                child: PopupMenuButton<String>(
                  key: const Key('add-tab'),
                  tooltip: 'New tab',
                  icon: Icon(Icons.add, size: tokens.spacing.icon),
                  style: _compactButton,
                  onOpened: () => unawaited(controller.refreshRuntimes()),
                  onSelected: (value) {
                    switch (value) {
                      case _openFolderValue:
                        controller.openFolder();
                      case _terminalValue:
                        launchTerminalFlow(context, controller);
                      case _terminalProfileValue:
                        launchTerminalFlow(context, controller, choose: true);
                      case _shellProfilesValue:
                        showProfilesDialog(context, controller);
                      case _agentProfileValue:
                        launchAnyRuntimeProfile(context, controller);
                      case _agentSettingsValue:
                        unawaited(openAgentSettings(context));
                      default:
                        if (value.startsWith(_agentPrefix)) {
                          launchAgentFlow(
                            context,
                            controller,
                            runtimeKind: value.substring(_agentPrefix.length),
                          );
                        } else {
                          controller.openView(value);
                        }
                    }
                  },
                  itemBuilder: (_) => [
                    for (final kind in launcherViews)
                      ThemedPopupMenuItem<String>(
                        key: Key('launch-${kind.id}'),
                        value: kind.id,
                        enabled: !kind.needsWorkspace || selected != null,
                        child: Text(
                          kind.needsWorkspace && selected == null
                              ? '${kind.label} (needs a workspace)'
                              : kind.label,
                        ),
                      ),
                    for (final kind in supportedRuntimeKinds)
                      ThemedPopupMenuItem<String>(
                        key: Key(
                          'launch-${kind == 'claude-code' ? 'agent-chat' : kind}',
                        ),
                        value: '$_agentPrefix$kind',
                        enabled:
                            selected != null &&
                            (blocked ??
                                    controller.runtimeUnavailableReason(
                                      kind,
                                    )) ==
                                null,
                        child: ListenableBuilder(
                          listenable: controller,
                          builder: (context, _) => _AgentLaunchLabel(
                            controller,
                            kind,
                            unavailable:
                                blocked ??
                                controller.runtimeUnavailableReason(kind) ??
                                (selected == null ? 'needs a workspace' : null),
                          ),
                        ),
                      ),
                    ThemedPopupMenuItem<String>(
                      key: const Key('launch-agent-profile'),
                      value: _agentProfileValue,
                      enabled:
                          selected != null &&
                          blocked == null &&
                          controller.agentsUnavailableReason == null,
                      child: const Text('Start with another profile...'),
                    ),
                    ThemedPopupMenuItem<String>(
                      key: const Key('agent-settings'),
                      value: _agentSettingsValue,
                      child: const Text('Agent settings...'),
                    ),
                    const PopupMenuDivider(),
                    ThemedPopupMenuItem<String>(
                      key: const Key('launch-terminal'),
                      value: _terminalValue,
                      enabled: reason == null,
                      child: Text(
                        'Terminal$suffix',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ThemedPopupMenuItem<String>(
                      key: const Key('launch-terminal-profile'),
                      value: _terminalProfileValue,
                      enabled: reason == null,
                      child: Text(
                        'Terminal with profile...$suffix',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ThemedPopupMenuItem<String>(
                      key: const Key('shell-profiles'),
                      value: _shellProfilesValue,
                      enabled: controller.terminalsUnavailableReason == null,
                      child: const Text('Shell profiles...'),
                    ),
                    const PopupMenuDivider(),
                    const ThemedPopupMenuItem<String>(
                      key: Key('open-folder'),
                      value: _openFolderValue,
                      child: Text('Open folder...'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final ButtonStyle _compactButton = IconButton.styleFrom(
  padding: EdgeInsets.zero,
  minimumSize: const Size.square(LayoutGeometry.tabAction),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

String? _agentStatus(WorkbenchController controller, LayoutTabNode tab) {
  // Surface approvals and failures before active work, then quiescent sessions.
  const priorities = {
    'Waiting for approval': 9,
    'Failed': 8,
    'Stopped or unknown': 7,
    'Stopping': 6,
    'Closing': 5,
    'Running': 4,
    'Starting': 3,
    'Idle': 2,
    'Saved, not running': 1,
    'Ended': 0,
  };
  String? status;
  var priority = -1;
  for (final pane in tab.panes) {
    if (pane.kind != agentChatKind) continue;
    final candidate = controller.agents.linkOf(pane.id)?.statusLabel ?? 'Ended';
    final candidatePriority = priorities[candidate]!;
    if (candidatePriority > priority) {
      status = candidate;
      priority = candidatePriority;
    }
  }
  return status;
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.controller,
    required this.tab,
    required this.active,
  });

  final WorkbenchController controller;
  final LayoutTabNode tab;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = KumikoTheme.of(context);
    final space = tokens.spacing;
    final movable = controller.canMoveIntoSplit(tab.id);
    final title = controller.tabTitle(tab);
    final agentStatus = _agentStatus(controller, tab);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: agentStatus == null
            ? LayoutGeometry.tabWidth
            : LayoutGeometry.agentTabWidth,
      ),
      child: Material(
        key: Key('tab-${tab.id}'),
        color: active ? tokens.surfaces.selected : tokens.surfaces.sunken,
        child: FocusOutline(
          builder: (node) => InkWell(
            key: ValueKey('select-tab-${tab.id}'),
            focusNode: node,
            onTap: () => controller.activateTab(tab.id),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Padding(
                    padding: EdgeInsets.only(left: space.sm),
                    child: Tooltip(
                      message: title,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                if (agentStatus case final status?)
                  Flexible(
                    child: Padding(
                      padding: EdgeInsets.only(left: space.rowInset),
                      child: AgentStatusChip(
                        status,
                        compact: true,
                        key: Key('tab-agent-status-${tab.id}'),
                      ),
                    ),
                  ),
                if (tab.paneCount > 1)
                  Padding(
                    padding: EdgeInsets.only(left: space.rowInset),
                    child: Text(
                      '${tab.paneCount}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                PopupMenuButton<String>(
                  key: Key('tab-menu-${tab.id}'),
                  tooltip: 'Tab actions',
                  icon: Icon(Icons.more_vert, size: space.indent),
                  style: _compactButton,
                  onSelected: (value) {
                    switch (value) {
                      case 'right':
                        controller.moveTabIntoSplit(
                          tab.id,
                          SplitDirection.horizontal,
                        );
                      case 'below':
                        controller.moveTabIntoSplit(
                          tab.id,
                          SplitDirection.vertical,
                        );
                      case 'close':
                        _closePanes(
                          context,
                          controller,
                          controller.panesOfTab(tab.id),
                        );
                    }
                  },
                  itemBuilder: (_) => [
                    ThemedPopupMenuItem<String>(
                      key: Key('move-split-right-${tab.id}'),
                      value: 'right',
                      enabled: movable,
                      child: const Text('Move into split right'),
                    ),
                    ThemedPopupMenuItem<String>(
                      key: Key('move-split-below-${tab.id}'),
                      value: 'below',
                      enabled: movable,
                      child: const Text('Move into split below'),
                    ),
                    const PopupMenuDivider(),
                    ThemedPopupMenuItem<String>(
                      key: Key('close-tab-${tab.id}'),
                      value: 'close',
                      child: const Text('Close tab'),
                    ),
                  ],
                ),
                IconButton(
                  key: Key('close-${tab.id}'),
                  tooltip: 'Close tab',
                  icon: Icon(Icons.close, size: space.indent),
                  style: _compactButton,
                  onPressed: () => _closePanes(
                    context,
                    controller,
                    controller.panesOfTab(tab.id),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// This discovery has no surface. Keep the saved tabs mounted offstage until
/// the user dismisses the notice or chooses a saved folder.
class _NotOpened extends StatelessWidget {
  const _NotOpened();

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(tokens.spacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("This worktree isn't open in Kumiko."),
            SizedBox(height: tokens.spacing.md),
            FilledButton.icon(
              onPressed: null,
              icon: Icon(Icons.folder_outlined, size: tokens.spacing.indent),
              label: const Text('Open'),
            ),
            SizedBox(height: tokens.spacing.sm),
            const Text('64 of 64 saved folders in use.'),
          ],
        ),
      ),
    );
  }
}

/// Scratch can launch a terminal; saved folders also offer a new agent chat.
class _AgentLaunchLabel extends StatelessWidget {
  const _AgentLaunchLabel(this.controller, this.kind, {this.unavailable});

  final WorkbenchController controller;
  final String kind;
  final String? unavailable;

  @override
  Widget build(BuildContext context) {
    final agent = WorkbenchController.runtimeLabel(kind);
    final detail = unavailable ?? controller.runtimeDefaultLabel(kind);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(agent),
        if (detail != null)
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.controller});

  final WorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    final space = tokens.spacing;
    final selected = controller.selectedWorkspace;
    final blocked = controller.launchBlockedReason(selected);
    final reason = blocked ?? controller.terminalsUnavailableReason;
    final chatReason = blocked ?? controller.agentsUnavailableReason;
    final style = tokens.typography.material.bodySmall!.copyWith(
      color: tokens.text.muted,
    );
    return ThemeOrnament(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              key: const Key('empty-state'),
              child: Padding(
                padding: EdgeInsets.all(space.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Nothing open here yet.',
                      textAlign: TextAlign.center,
                      style: tokens.typography.material.bodyMedium!.copyWith(
                        color: tokens.text.muted,
                      ),
                    ),
                    SizedBox(height: space.md),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: space.sm,
                      runSpacing: space.sm,
                      children: [
                        FilledButton.icon(
                          key: const Key('new-terminal'),
                          onPressed: reason == null
                              ? () => launchTerminalFlow(context, controller)
                              : null,
                          icon: Icon(Icons.terminal, size: space.indent),
                          label: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('New terminal'),
                              Text(
                                newTerminalShortcutLabel(),
                                style: tokens.typography.material.labelSmall,
                              ),
                            ],
                          ),
                        ),
                        if (selected != null)
                          for (final kind in supportedRuntimeKinds)
                            OutlinedButton.icon(
                              key: Key('new-agent-$kind'),
                              onPressed:
                                  (blocked ??
                                          controller.runtimeUnavailableReason(
                                            kind,
                                          )) ==
                                      null
                                  ? () => launchAgentFlow(
                                      context,
                                      controller,
                                      runtimeKind: kind,
                                    )
                                  : null,
                              icon: Icon(
                                Icons.chat_bubble_outline,
                                size: space.indent,
                              ),
                              label: _AgentLaunchLabel(controller, kind),
                            ),
                      ],
                    ),
                    if (reason != null)
                      Padding(
                        padding: EdgeInsets.only(top: space.sm),
                        child: Text(
                          'A terminal cannot be started: $reason${reason.endsWith('.') ? '' : '.'}',
                          textAlign: TextAlign.center,
                          style: style,
                        ),
                      ),
                    if (selected != null &&
                        chatReason != null &&
                        chatReason != reason)
                      Padding(
                        padding: EdgeInsets.only(top: space.sm),
                        child: Text(
                          'An agent chat cannot be started: $chatReason.',
                          textAlign: TextAlign.center,
                          style: style,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --- pane tree ---------------------------------------------------------------

class _NodeView extends StatelessWidget {
  const _NodeView(this.controller, this.node);

  final WorkbenchController controller;
  final LayoutNode node;

  @override
  Widget build(BuildContext context) => switch (node) {
    final PaneNode p => _PaneView(
      key: ValueKey('pane-view-${p.id}'),
      controller: controller,
      pane: p,
    ),
    final SplitNode s => _SplitView(
      key: ValueKey('split-view-${s.id}'),
      controller: controller,
      node: s,
    ),
  };
}

class _SplitView extends StatelessWidget {
  const _SplitView({super.key, required this.controller, required this.node});

  final WorkbenchController controller;
  final SplitNode node;

  /// Moves the divider by [share] from the current ratio: several updates
  /// can arrive before the rebuild that would refresh [node].
  void _drag(double share) {
    final current = controller.ratioOf(node.id) ?? node.ratio;
    controller.setRatio(node.id, current + share);
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = node.direction == SplitDirection.horizontal;
    return LayoutBuilder(
      builder: (context, constraints) {
        final total = horizontal ? constraints.maxWidth : constraints.maxHeight;
        final available = (total - LayoutGeometry.splitDragTarget).clamp(
          1.0,
          double.infinity,
        );
        final firstSize = available * node.ratio;
        final first = SizedBox(
          width: horizontal ? firstSize : null,
          height: horizontal ? null : firstSize,
          child: _NodeView(controller, node.first),
        );
        final handle = MouseRegion(
          cursor: horizontal
              ? SystemMouseCursors.resizeColumn
              : SystemMouseCursors.resizeRow,
          child: GestureDetector(
            key: Key('split-handle-${node.id}'),
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: horizontal
                ? (d) => _drag(d.delta.dx / available)
                : null,
            onVerticalDragUpdate: horizontal
                ? null
                : (d) => _drag(d.delta.dy / available),
            child: SizedBox(
              width: horizontal ? LayoutGeometry.splitDragTarget : null,
              height: horizontal ? null : LayoutGeometry.splitDragTarget,
              child: ColoredBox(
                color: Theme.of(context).dividerColor,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        final second = Expanded(child: _NodeView(controller, node.second));
        return horizontal
            ? Row(children: [first, handle, second])
            : Column(children: [first, handle, second]);
      },
    );
  }
}

/// One pane: a thin header and the view, through one path for every kind.
class _PaneView extends StatelessWidget {
  const _PaneView({super.key, required this.controller, required this.pane});

  final WorkbenchController controller;
  final PaneNode pane;

  @override
  Widget build(BuildContext context) {
    final focused = controller.focusedInSurface(pane.id);
    return Column(
      key: Key('pane-${pane.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PaneHeader(controller: controller, pane: pane, focused: focused),
        Expanded(
          child: ClipRect(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => controller.focusPane(pane.id),
              child: _PaneBody(controller: controller, pane: pane),
            ),
          ),
        ),
      ],
    );
  }
}

class _PaneHeader extends StatelessWidget {
  const _PaneHeader({
    required this.controller,
    required this.pane,
    required this.focused,
  });

  final WorkbenchController controller;
  final PaneNode pane;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = KumikoTheme.of(context);
    final space = tokens.spacing;
    final workspace = pane.workspace == null
        ? null
        : controller.workspace(pane.workspace!);
    final unavailable =
        workspace != null &&
        controller.effectiveAvailability(workspace) == Availability.unavailable;
    final reason =
        controller.launchBlockedReason(pane.workspace) ??
        controller.terminalsUnavailableReason;
    final tab = controller.document!.tabOf(pane.id);
    final canMove = tab != null && tab.paneCount > 1;
    String splitTip(String label) =>
        reason == null ? label : '$label ($reason)';
    void split(SplitDirection direction) => launchTerminalFlow(
      context,
      controller,
      splitOf: pane.id,
      direction: direction,
    );
    void close() => _closePanes(context, controller, [pane.id]);

    final name = controller.paneTitle(pane);
    final title = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.focusPane(pane.id),
      child: Row(
        children: [
          Flexible(
            child: Padding(
              padding: EdgeInsets.only(left: space.sm),
              child: Tooltip(
                message: name,
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium,
                ),
              ),
            ),
          ),
          if (unavailable)
            Flexible(
              child: Padding(
                padding: EdgeInsets.only(left: space.rowInset),
                child: Text(
                  'unavailable',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    return Material(
      key: Key('pane-header-${pane.id}'),
      color: tokens.surfaces.raised,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          focused
              ? Container(
                  key: Key('focused-pane-${pane.id}'),
                  height: space.tight,
                  color: tokens.edges.focus,
                )
              : SizedBox(height: space.tight),
          SizedBox(
            height: LayoutGeometry.paneHeader,
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < LayoutGeometry.paneHeaderWide) {
                  return Row(
                    children: [
                      Expanded(child: title),
                      PopupMenuButton<String>(
                        key: Key('pane-menu-${pane.id}'),
                        tooltip: 'Pane actions',
                        icon: Icon(Icons.more_vert, size: space.indent),
                        style: _paneButtonStyle,
                        onSelected: (value) => switch (value) {
                          'right' => split(SplitDirection.horizontal),
                          'down' => split(SplitDirection.vertical),
                          'move' => controller.movePaneToNewTab(pane.id),
                          _ => close(),
                        },
                        itemBuilder: (_) => [
                          ThemedPopupMenuItem<String>(
                            key: Key('split-right-${pane.id}'),
                            value: 'right',
                            enabled: reason == null,
                            child: Text(splitTip('Split right')),
                          ),
                          ThemedPopupMenuItem<String>(
                            key: Key('split-down-${pane.id}'),
                            value: 'down',
                            enabled: reason == null,
                            child: Text(splitTip('Split down')),
                          ),
                          ThemedPopupMenuItem<String>(
                            key: Key('move-${pane.id}'),
                            value: 'move',
                            enabled: canMove,
                            child: const Text('Move to new tab'),
                          ),
                          ThemedPopupMenuItem<String>(
                            key: Key('close-pane-${pane.id}'),
                            value: 'close',
                            child: const Text('Close pane'),
                          ),
                        ],
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: title),
                    IconButton(
                      key: Key('split-right-${pane.id}'),
                      tooltip: splitTip('Split right'),
                      icon: Icon(Icons.vertical_split, size: space.indent),
                      style: _paneButtonStyle,
                      onPressed: reason == null
                          ? () => split(SplitDirection.horizontal)
                          : null,
                    ),
                    IconButton(
                      key: Key('split-down-${pane.id}'),
                      tooltip: splitTip('Split down'),
                      icon: Icon(Icons.horizontal_split, size: space.indent),
                      style: _paneButtonStyle,
                      onPressed: reason == null
                          ? () => split(SplitDirection.vertical)
                          : null,
                    ),
                    IconButton(
                      key: Key('move-${pane.id}'),
                      tooltip: 'Move to new tab',
                      icon: Icon(Icons.open_in_new, size: space.indent),
                      style: _paneButtonStyle,
                      onPressed: canMove
                          ? () => controller.movePaneToNewTab(pane.id)
                          : null,
                    ),
                    IconButton(
                      key: Key('close-pane-${pane.id}'),
                      tooltip: 'Close pane',
                      icon: Icon(Icons.close, size: space.indent),
                      style: _paneButtonStyle,
                      onPressed: close,
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

final ButtonStyle _paneButtonStyle = IconButton.styleFrom(
  padding: EdgeInsets.zero,
  minimumSize: const Size.square(LayoutGeometry.paneHeader),
  fixedSize: const Size.square(LayoutGeometry.paneHeader),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

class _PaneBody extends StatelessWidget {
  const _PaneBody({required this.controller, required this.pane});

  final WorkbenchController controller;
  final PaneNode pane;

  @override
  Widget build(BuildContext context) {
    if (pane.kind == workspaceOverviewKind) {
      return WorkspaceOverview(
        controller: controller,
        workspaceId: pane.workspace,
      );
    }
    if (pane.kind == agentChatKind) {
      final profileId = controller.agents.linkOf(pane.id)?.runtimeProfileId;
      return AgentPaneView(
        key: ValueKey('agent-view-${pane.id}'),
        controller: controller.agents,
        paneId: pane.id,
        focused: controller.focusedInSurface(pane.id),
        closeFailedStream: () => _closePanes(context, controller, [pane.id]),
        editFailedProfile: profileId == null
            ? null
            : () => openAgentSettings(context, profileId: profileId),
        chooseRuntimeProfile: (profiles) => chooseRecoveryRuntime(
          context,
          controller,
          profiles,
          // Recovery guidance names the saved conversation's runtime.
          runtimeKind:
              controller.agents.linkOf(pane.id)?.runtimeKind ?? 'claude-code',
        ),
      );
    }
    if (pane.kind == ompChildKind) {
      return OmpChildPaneView(
        key: ValueKey('omp-child-view-${pane.id}'),
        controller: controller.agents,
        paneId: pane.id,
      );
    }
    if (pane.kind == terminalKind) {
      return TerminalPaneView(
        key: ValueKey('terminal-view-${pane.id}'),
        controller: controller,
        pane: pane,
      );
    }
    return SingleChildScrollView(
      padding: EdgeInsets.all(KumikoTheme.of(context).spacing.md),
      child: Text(
        'Unsupported view: this version of Kumiko does not know the view kind '
        '"${pane.kind}". It is kept as it is.',
      ),
    );
  }
}

/// The Workspace overview view (design D7): path, identity, availability,
/// cleanup state with a link to the filtered list, Check again.
class WorkspaceOverview extends StatelessWidget {
  const WorkspaceOverview({
    super.key,
    required this.controller,
    required this.workspaceId,
  });

  final WorkbenchController controller;
  final String? workspaceId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final space = KumikoTheme.of(context).spacing;
    final id = workspaceId;
    final record = id == null ? null : controller.workspace(id);
    if (id == null || record == null) {
      return Padding(
        padding: EdgeInsets.all(space.md),
        child: const Text('This workspace is no longer listed.'),
      );
    }
    final availability = switch (record.availability) {
      Availability.available => 'available',
      Availability.checking => 'checking',
      Availability.unavailable =>
        'unavailable${record.reason == null ? '' : ' (${record.reason})'}',
    };
    return SingleChildScrollView(
      key: Key('overview-$id'),
      padding: EdgeInsets.all(space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(record.label, style: theme.textTheme.headlineSmall),
          Text(record.path),
          Text('Identity: ${record.identity}'),
          Text('Availability: $availability'),
          SizedBox(height: space.sm),
          if (record.cleanup.groups > 0)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Cleanup unresolved: ${record.cleanup.groups} '
                  '${record.cleanup.groups == 1 ? 'group' : 'groups'}',
                ),
                TextButton(
                  onPressed: () => showCleanupList(context, controller, id),
                  child: const Text('Show cleanup list'),
                ),
              ],
            )
          else
            const Text('No unresolved cleanup'),
          SizedBox(height: space.sm),
          OutlinedButton(
            key: Key('overview-check-$id'),
            onPressed: () => controller.checkAgain(id),
            child: const Text('Check again'),
          ),
        ],
      ),
    );
  }
}

/// What takes focus after a floating panel closes (design D7).
enum _Then {
  /// A dismissal: the rail button that opened it.
  rail,

  /// Its rail went away: the centre's focused pane, or the centre.
  centre,

  /// A choice in it: where the selection put focus, else the centre.
  choice,

  /// A click outside it: where the click put focus. When the click put it
  /// nowhere, where focus was before the float opened.
  outside,
}

/// The page's one live drag (design D4). Nothing is saved until it ends.
class _PanelDrag {
  _PanelDrag(this.id, this.floating, this.edge);

  final int id;

  /// The presentation the drag started in; it ends cancelled when that
  /// edge goes away, even if the side gets an edge in the other one.
  final bool floating;

  /// What the pointer has done since the drag started.
  EdgeDrag edge;

  PanelSide get side => edge.side;

  bool get pastCollapse => edge.pastCollapse;
}
