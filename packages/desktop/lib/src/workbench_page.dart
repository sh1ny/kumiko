import 'dart:async';

import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:host_protocol/host_protocol.dart';

import 'agent/agent_controller.dart';
import 'agent/agent_pane_view.dart';
import 'agent/runtime_profiles_dialog.dart';
import 'cleanup_controller.dart';
import 'cleanup_list_view.dart';
import 'layout_geometry.dart';
import 'project_create_dialog.dart';
import 'project_forget_dialog.dart';
import 'terminal/profiles_dialog.dart';
import 'terminal/terminal_pane_view.dart';
import 'theme/focus_outline.dart';
import 'theme/kumiko_theme.dart';
import 'theme/theme_ornament.dart';
import 'workbench_controller.dart';

const String _openFolderValue = '#open-folder';
const String _terminalValue = '#terminal';
const String _terminalProfileValue = '#terminal-profile';
const String _shellProfilesValue = '#shell-profiles';
const String _agentValue = '#agent';
const String _agentProfileValue = '#agent-profile';
const String _runtimeProfilesValue = '#runtime-profiles';

/// The workbench: workspaces sidebar, a tab strip over the active tab's pane
/// tree, notices.
class WorkbenchPage extends StatefulWidget {
  const WorkbenchPage({super.key, required this.controller, this.cleanup});

  final WorkbenchController controller;

  /// The host's whole *cleanup unresolved* list, including entries for
  /// directories that are not (or no longer) workspaces.
  final CleanupController? cleanup;

  @override
  State<WorkbenchPage> createState() => _WorkbenchPageState();
}

class _WorkbenchPageState extends State<WorkbenchPage> {
  WorkbenchController get controller => widget.controller;
  CleanupController? get cleanup => widget.cleanup;
  final _creation = GlobalKey<WorktreeDialogHostState>();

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
    super.dispose();
  }

  /// Ctrl+Shift+T (Cmd+T on macOS): New terminal.
  KeyEventResult _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyT) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final matches = defaultTargetPlatform == TargetPlatform.macOS
        ? keyboard.isMetaPressed &&
              !keyboard.isControlPressed &&
              !keyboard.isShiftPressed &&
              !keyboard.isAltPressed
        : keyboard.isControlPressed &&
              keyboard.isShiftPressed &&
              !keyboard.isAltPressed &&
              !keyboard.isMetaPressed;
    if (!matches || controller.layout == null) return KeyEventResult.ignored;
    // A dialog or other modal route above the workbench keeps the chord.
    if (ModalRoute.of(context)?.isCurrent == false ||
        _creation.currentState?.modal == true) {
      return KeyEventResult.ignored;
    }
    unawaited(launchTerminalFlow(context, controller));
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
            return Column(
              children: [
                ..._notices(context),
                Expanded(
                  child: Row(
                    children: [
                      if (document.sidebarCollapsed)
                        _CollapsedStrip(controller: controller)
                      else
                        _Sidebar(controller: controller),
                      Expanded(child: _CentralArea(controller: controller)),
                    ],
                  ),
                ),
                _StatusBar(controller: controller, cleanup: cleanup),
              ],
            );
          },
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
  const _StatusBar({required this.controller, required this.cleanup});

  final WorkbenchController controller;
  final CleanupController? cleanup;

  @override
  Widget build(BuildContext context) {
    final hello = controller.hello;
    if (hello == null) return const SizedBox.shrink();
    final cleanup = this.cleanup;
    final space = KumikoTheme.of(context).spacing;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: space.md,
        vertical: space.tight,
      ),
      child: Row(
        children: [
          const Flexible(
            child: Text(
              'Host connected',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(width: space.md),
          Expanded(
            child: Text(
              'Protocol version ${hello.version}, host ${hello.hostVersion}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // Always reachable, also with the sidebar collapsed and for
          // entries no workspace badge leads to.
          if (cleanup != null)
            Flexible(
              child: ListenableBuilder(
                listenable: cleanup,
                builder: (context, _) {
                  final workspaces = cleanup.unresolvedWorkspaces;
                  if (workspaces == 0) return const SizedBox.shrink();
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
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

// --- sidebar -----------------------------------------------------------------

class _CollapsedStrip extends StatelessWidget {
  const _CollapsedStrip({required this.controller});

  final WorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    // Follows the chats themselves, so a chat in any folder that starts or
    // stops waiting for approval marks the control at once (S3).
    return SizedBox(
      width: LayoutGeometry.sidebarCollapsed,
      child: Align(
        alignment: Alignment.topCenter,
        child: _StatusOf<int>(
          key: const Key('expand-approval-watch'),
          listenable: Listenable.merge(controller.allChats),
          select: () => controller.chatsWaitingForApproval,
          builder: (context, waiting) {
            return IconButton(
              key: const Key('expand-sidebar'),
              tooltip: switch (waiting) {
                0 => 'Expand sidebar',
                1 => 'Expand sidebar. A chat is waiting for approval.',
                _ => 'Expand sidebar. $waiting chats are waiting for approval.',
              },
              icon: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.chevron_right),
                  if (waiting > 0)
                    Icon(
                      Icons.front_hand_outlined,
                      key: const Key('expand-approval'),
                      size: tokens.spacing.icon,
                      color: tokens.status.warning.foreground,
                    ),
                ],
              ),
              onPressed: () => controller.setSidebarCollapsed(false),
            );
          },
        ),
      ),
    );
  }
}

class _Sidebar extends StatefulWidget {
  const _Sidebar({required this.controller});

  final WorkbenchController controller;

  @override
  State<_Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<_Sidebar> {
  final _folded = <String>{};

  WorkbenchController get controller => widget.controller;

  List<Widget> _rows(String? selected) {
    // Anchor each group's actions to its main checkout when saved. A project
    // with no saved main still needs one place to review all saved folders.
    final owners = <String, WorkspaceRecord>{};
    final lastInGroup = <String, String>{};
    final multiple = <String>{};
    final rows = controller.workspaces;
    for (final row in rows) {
      final membership = controller.displayMembership(row);
      if (membership == null) continue;
      final group = membership.group;
      lastInGroup[group] = row.id;
      if (owners.containsKey(group)) {
        multiple.add(group);
        if (membership.kind != ProjectRowKind.main) continue;
      }
      owners[group] = row;
    }
    _folded.retainAll(multiple);

    final tiles = <Widget>[];
    for (final row in rows) {
      final group = controller.displayMembership(row)?.group;
      final owner = owners[group] ?? row;
      final folded = _folded.contains(group);
      if (folded && owner.id != row.id) continue;
      tiles.add(
        _WorkspaceTile(
          key: ValueKey('ws-tile-${row.id}'),
          controller: controller,
          record: row,
          selected: selected == row.id,
          owner: owner,
          folded: folded,
          toggleFold:
              owner.id == row.id && group != null && multiple.contains(group)
              ? () => setState(() {
                  if (!_folded.remove(group)) _folded.add(group);
                })
              : null,
          reveal: (id) {
            if (_folded.contains(group)) setState(() => _folded.remove(group));
            controller.selectWorkspace(id);
          },
        ),
      );
      if (!folded && lastInGroup[group] == row.id) {
        tiles.add(NewWorktreeButton(controller: controller, owner: owner));
      }
    }
    return tiles;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    final space = tokens.spacing;
    final selected = controller.selectedWorkspace;
    final scratchSelected = selected == null;
    return SizedBox(
      key: const Key('sidebar'),
      width: LayoutGeometry.sidebar,
      child: Material(
        color: tokens.surfaces.sunken,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(left: space.md),
                    child: Text(
                      'Kumiko',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Collapse sidebar',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => controller.setSidebarCollapsed(true),
                ),
              ],
            ),
            FocusOutline(
              builder: (node) => ListTile(
                focusNode: node,
                key: const Key('scratch'),
                dense: true,
                selected: scratchSelected,
                onTap: controller.selectScratch,
                leading: const Icon(Icons.edit_note),
                title: const Text('Scratch'),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                space.lg,
                space.sm,
                space.lg,
                space.xs,
              ),
              child: Text(
                'Workspaces',
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: tokens.text.muted),
              ),
            ),
            Expanded(child: ListView(children: _rows(selected))),
            Padding(
              padding: EdgeInsets.all(space.sm),
              child: FilledButton.tonal(
                style: tonalControl(tokens),
                onPressed: () => controller.openFolder(),
                child: const Text('Open folder'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkspaceTile extends StatelessWidget {
  const _WorkspaceTile({
    super.key,
    required this.controller,
    required this.record,
    required this.selected,
    required this.owner,
    required this.folded,
    required this.toggleFold,
    required this.reveal,
  });

  final WorkbenchController controller;
  final WorkspaceRecord record;
  final bool selected;
  final WorkspaceRecord owner;
  final bool folded;
  final VoidCallback? toggleFold;
  final ValueChanged<String> reveal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = KumikoTheme.of(context);
    final space = tokens.spacing;
    final unavailable = record.availability == Availability.unavailable;
    return Material(
      key: Key('ws-${record.id}'),
      color: selected ? tokens.surfaces.selected : tokens.surfaces.sunken,
      child: FocusOutline(
        builder: (node) => InkWell(
          focusNode: node,
          onTap: () => controller.selectWorkspace(record.id),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              space.lg,
              space.rowInset,
              space.xs,
              space.rowInset,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (toggleFold != null)
                      IconButton(
                        key: Key('fold-${record.id}'),
                        tooltip: folded ? 'Expand project' : 'Fold project',
                        style: _compactButton,
                        icon: Icon(
                          folded ? Icons.chevron_right : Icons.expand_more,
                        ),
                        onPressed: toggleFold,
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(record.label, style: theme.textTheme.titleSmall),
                          Text(
                            record.path,
                            style: theme.textTheme.bodySmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    ProjectActions(
                      controller: controller,
                      row: record,
                      owner: owner,
                      folded: folded,
                      reveal: reveal,
                    ),
                  ],
                ),
                _FolderStatus(controller: controller, workspaceId: record.id),
                if (record.availability == Availability.checking)
                  Text('Checking...', style: theme.textTheme.bodySmall),
                if (unavailable) ...[
                  Text(
                    'Unavailable${record.reason == null ? '' : ': ${record.reason}'}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                  TextButton(
                    key: Key('check-${record.id}'),
                    onPressed: () => controller.checkAgain(record.id),
                    child: const Text('Check again'),
                  ),
                ],
                if (record.cleanup.groups > 0)
                  FocusOutline(
                    builder: (node) => InkWell(
                      focusNode: node,
                      key: Key('badge-${record.id}'),
                      onTap: () =>
                          showCleanupList(context, controller, record.id),
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: space.tight),
                        child: Text(
                          'Cleanup unresolved',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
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

/// The most urgent agent status of [workspaceId]'s chats, shown or not
/// (S3). It follows the chats themselves, so streamed text rebuilds only
/// this line.
class _FolderStatus extends StatelessWidget {
  const _FolderStatus({required this.controller, required this.workspaceId});

  final WorkbenchController controller;
  final String workspaceId;

  @override
  Widget build(BuildContext context) {
    final chats = controller.chatsOf(workspaceId);
    if (chats.isEmpty) return const SizedBox.shrink();
    return _StatusOf<FolderAgentStatus?>(
      key: Key('ws-status-watch-$workspaceId'),
      listenable: Listenable.merge(chats),
      select: () => controller.folderStatus(workspaceId),
      builder: (context, status) {
        if (status == null) return const SizedBox.shrink();
        final tokens = KumikoTheme.of(context);
        final space = tokens.spacing;
        final (icon, color) = switch (status) {
          FolderAgentStatus.approval => (
            Icons.front_hand_outlined,
            tokens.status.warning.foreground,
          ),
          FolderAgentStatus.failed => (
            Icons.error_outline,
            tokens.status.error.foreground,
          ),
          FolderAgentStatus.stoppedOrUnknown => (
            Icons.help_outline,
            tokens.text.secondary,
          ),
          FolderAgentStatus.working ||
          FolderAgentStatus.delegated ||
          FolderAgentStatus.ompMayBeWorking => (
            Icons.play_arrow_outlined,
            tokens.accent,
          ),
        };
        return Padding(
          key: Key('ws-status-$workspaceId'),
          padding: EdgeInsets.only(top: space.tight),
          child: Row(
            children: [
              Icon(icon, size: space.icon, color: color),
              SizedBox(width: space.xs),
              Flexible(
                child: Text(
                  status.label,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: color),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Builds from [select] over [listenable], again only when the selected value
/// changes: a chat notifies on every streamed text batch, and the sidebar's
/// status controls must not rebuild for those.
class _StatusOf<T> extends StatefulWidget {
  const _StatusOf({
    super.key,
    required this.listenable,
    required this.select,
    required this.builder,
  });

  final Listenable listenable;
  final T Function() select;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<_StatusOf<T>> createState() => _StatusOfState<T>();
}

class _StatusOfState<T> extends State<_StatusOf<T>> {
  late T _value = widget.select();

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_changed);
  }

  @override
  void didUpdateWidget(_StatusOf<T> old) {
    super.didUpdateWidget(old);
    old.listenable.removeListener(_changed);
    widget.listenable.addListener(_changed);
    _value = widget.select();
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final value = widget.select();
    if (value == _value) return;
    setState(() => _value = value);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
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
    final active = document.selectedSurface.active;
    return Column(
      key: const Key('central-area'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TabStrip(controller: controller),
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
              if (active == null)
                KeyedSubtree(
                  key: const ValueKey('empty-state-body'),
                  child: _EmptyState(controller: controller),
                ),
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
    final reason = controller.terminalsUnavailableReason;
    final suffix = reason == null ? '' : ' ($reason)';
    final ompUnavailable = controller.ompUnavailableReason;
    return Material(
      color: tokens.surfaces.raised,
      child: SizedBox(
        key: const Key('tab-strip'),
        height: LayoutGeometry.tabStrip,
        child: Row(
          children: [
            Expanded(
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
            PopupMenuButton<String>(
              key: const Key('add-tab'),
              tooltip: 'New tab',
              icon: Icon(Icons.add, size: tokens.spacing.icon),
              style: _compactButton,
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
                  case _agentValue:
                    launchAgentFlow(context, controller);
                  case _agentProfileValue:
                    launchAgentFlow(context, controller, choose: true);
                  case '#codex':
                    launchAgentFlow(context, controller, runtimeKind: 'codex');
                  case '#codex-profile':
                    launchAgentFlow(
                      context,
                      controller,
                      runtimeKind: 'codex',
                      choose: true,
                    );
                  case '#omp':
                    launchAgentFlow(context, controller, runtimeKind: 'omp');
                  case '#omp-profile':
                    launchAgentFlow(
                      context,
                      controller,
                      runtimeKind: 'omp',
                      choose: true,
                    );
                  case _runtimeProfilesValue:
                    showRuntimeProfilesDialog(context, controller);
                  default:
                    controller.openView(value);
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
                ThemedPopupMenuItem<String>(
                  key: const Key('launch-agent-chat'),
                  value: _agentValue,
                  enabled:
                      selected != null &&
                      controller.agentsUnavailableReason == null,
                  child: Text(
                    controller.agentsUnavailableReason != null
                        ? 'Claude Code (${controller.agentsUnavailableReason})'
                        : selected == null
                        ? 'Claude Code (needs a workspace)'
                        : 'Claude Code',
                  ),
                ),
                ThemedPopupMenuItem<String>(
                  key: const Key('launch-agent-profile'),
                  value: _agentProfileValue,
                  enabled:
                      selected != null &&
                      controller.agentsUnavailableReason == null,
                  child: const Text('Claude Code with runtime profile...'),
                ),
                ThemedPopupMenuItem<String>(
                  key: const Key('launch-codex'),
                  value: '#codex',
                  enabled:
                      selected != null &&
                      controller.codexUnavailableReason == null,
                  child: Text(
                    controller.agentsUnavailableReason != null
                        ? 'Codex unavailable'
                        : controller.codexUnavailableReason != null
                        ? 'Codex (${controller.codexUnavailableReason})'
                        : selected == null
                        ? 'Codex (needs a workspace)'
                        : 'Codex',
                  ),
                ),
                ThemedPopupMenuItem<String>(
                  key: const Key('launch-codex-profile'),
                  value: '#codex-profile',
                  enabled:
                      selected != null &&
                      controller.codexUnavailableReason == null,
                  child: const Text('Codex with runtime profile...'),
                ),
                for (final (value, label) in const [
                  ('omp', 'OMP'),
                  ('omp-profile', 'OMP with runtime profile...'),
                ])
                  ThemedPopupMenuItem<String>(
                    key: Key('launch-$value'),
                    value: '#$value',
                    enabled: selected != null && ompUnavailable == null,
                    child: Text(
                      ompUnavailable != null
                          ? '$label ($ompUnavailable)'
                          : selected == null
                          ? '$label (needs a workspace)'
                          : label,
                    ),
                  ),
                ThemedPopupMenuItem<String>(
                  key: const Key('runtime-profiles'),
                  value: _runtimeProfilesValue,
                  enabled: controller.agentsUnavailableReason == null,
                  child: const Text('Runtime profiles...'),
                ),
                const PopupMenuDivider(),
                ThemedPopupMenuItem<String>(
                  key: const Key('launch-terminal'),
                  value: _terminalValue,
                  enabled: reason == null,
                  child: Text('Terminal$suffix'),
                ),
                ThemedPopupMenuItem<String>(
                  key: const Key('launch-terminal-profile'),
                  value: _terminalProfileValue,
                  enabled: reason == null,
                  child: const Text('Terminal with profile...'),
                ),
                ThemedPopupMenuItem<String>(
                  key: const Key('shell-profiles'),
                  value: _shellProfilesValue,
                  enabled: reason == null,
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
          ],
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
    final agentStatus = _agentStatus(controller, tab);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: agentStatus == null
            ? LayoutGeometry.tabWidth
            : LayoutGeometry.agentTabWidth,
      ),
      child: Material(
        key: Key('tab-${tab.id}'),
        color: active ? tokens.surfaces.selected : tokens.surfaces.raised,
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
                    child: Text(
                      controller.tabTitle(tab),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

/// No tab is open: a short message and a prominent New terminal.
class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.controller});

  final WorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    final space = tokens.spacing;
    final reason = controller.terminalsUnavailableReason;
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
                      'No tab is open.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    SizedBox(height: space.md),
                    FilledButton(
                      key: const Key('new-terminal'),
                      onPressed: reason == null
                          ? () => launchTerminalFlow(context, controller)
                          : null,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'New terminal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            newTerminalShortcutLabel(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tokens.typography.material.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (reason != null)
                      Padding(
                        padding: EdgeInsets.only(top: space.sm),
                        child: Text(
                          'A terminal cannot be started: $reason.',
                          textAlign: TextAlign.center,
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
    final unavailable = workspace?.availability == Availability.unavailable;
    final reason = controller.terminalsUnavailableReason;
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

    final title = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.focusPane(pane.id),
      child: Row(
        children: [
          Flexible(
            child: Padding(
              padding: EdgeInsets.only(left: space.sm),
              child: Text(
                controller.paneTitle(pane),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium,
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
      return AgentPaneView(
        key: ValueKey('agent-view-${pane.id}'),
        controller: controller.agents,
        paneId: pane.id,
        focused: controller.focusedInSurface(pane.id),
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
