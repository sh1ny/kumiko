import 'package:domain/domain.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'agent/agent_controller.dart';
import 'layout_geometry.dart';
import 'theme/focus_outline.dart';
import 'theme/kumiko_theme.dart';
import 'workbench_controller.dart';

/// The centre always occupies the same slot. Only the siblings on its right
/// change when the folder, panel preference or window width changes.
class ProjectSessions extends StatefulWidget {
  const ProjectSessions({
    super.key,
    required this.controller,
    required this.windowWidth,
    required this.child,
  });

  final WorkbenchController controller;
  final double windowWidth;
  final Widget child;

  @override
  State<ProjectSessions> createState() => _ProjectSessionsState();
}

class _ProjectSessionsState extends State<ProjectSessions> {
  WorkbenchController get controller => widget.controller;
  bool get wide => widget.windowWidth >= LayoutGeometry.sessionsWide;

  // A narrow drawer and a capacity preview are temporary. Neither writes the
  // wide preference of the saved folder behind it.
  (String?, NotOpened?, bool) get _view =>
      (controller.selectedWorkspace, controller.notOpened, wide);
  late var _current = _view;
  bool _toggled = false;

  @override
  void didUpdateWidget(ProjectSessions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_current != _view) {
      _current = _view;
      _toggled = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final (folder, preview, wide) = _current;
    final available = folder != null || preview != null;
    final persistent = wide && preview == null;
    final open = persistent
        ? !controller.panelHidden(folder)
        : wide != _toggled;
    void toggle() {
      if (persistent) {
        controller.setPanelHidden(folder, open);
      } else {
        setState(() => _toggled = !_toggled);
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _RestorePanel(
            restore: available && wide && !open ? toggle : null,
            child: widget.child,
          ),
        ),
        if (available && !wide) _SessionsStrip(open: open, toggle: toggle),
        if (available && open)
          _SessionsPanel(
            controller: controller,
            width: LayoutGeometry.sessionsPanelWidth(widget.windowWidth),
            hide: wide ? toggle : null,
          ),
      ],
    );
  }
}

class _RestorePanel extends InheritedWidget {
  const _RestorePanel({required this.restore, required super.child});
  final VoidCallback? restore;

  @override
  bool updateShouldNotify(_RestorePanel oldWidget) =>
      restore != oldWidget.restore;
}

/// The header only needs a Panel button when there is no icon strip or tab.
class SessionsRestoreButton extends StatelessWidget {
  const SessionsRestoreButton({super.key});

  @override
  Widget build(BuildContext context) {
    final restore = context
        .dependOnInheritedWidgetOfExactType<_RestorePanel>()
        ?.restore;
    if (restore == null) return const SizedBox.shrink();
    final space = KumikoTheme.of(context).spacing;
    return OutlinedButton.icon(
      key: const Key('sessions-toggle'),
      onPressed: restore,
      icon: Icon(Icons.view_sidebar_outlined, size: space.indent),
      label: const Text('Panel'),
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(horizontal: space.inline),
        minimumSize: const Size.square(LayoutGeometry.tabAction),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

class _SessionsStrip extends StatelessWidget {
  const _SessionsStrip({required this.open, required this.toggle});
  final bool open;
  final VoidCallback toggle;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    return Container(
      key: const Key('sessions-strip'),
      width: LayoutGeometry.sessionsStrip,
      decoration: BoxDecoration(
        color: theme.surfaces.sunken,
        border: Border(left: BorderSide(color: theme.edges.subtle)),
      ),
      alignment: Alignment.topCenter,
      padding: EdgeInsets.only(top: space.rowInset),
      child: IconButton(
        key: const Key('sessions-toggle'),
        tooltip: open ? 'Hide Sessions' : 'Show Sessions',
        icon: Icon(Icons.history, size: space.icon),
        isSelected: open,
        style: IconButton.styleFrom(
          backgroundColor: open ? theme.surfaces.selected : null,
          minimumSize: Size.square(space.xxxl),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: toggle,
      ),
    );
  }
}

class _SessionsPanel extends StatelessWidget {
  const _SessionsPanel({
    required this.controller,
    required this.width,
    required this.hide,
  });
  final WorkbenchController controller;
  final double width;
  final VoidCallback? hide;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    final edge = BorderSide(color: theme.edges.subtle);
    final layout = controller.notOpened == null ? controller.layout : null;
    final entries = <_Chat>[];
    if (layout != null) {
      for (final (index, tab) in layout.tabs.indexed) {
        _collectChats(entries, tab, tab.root, 'Tab ${index + 1}');
      }
    }
    final focused = layout?.focusedPane;
    final muted = theme.typography.material.bodySmall?.copyWith(
      color: theme.text.muted,
    );
    return Container(
      key: const Key('sessions-panel'),
      width: width,
      decoration: BoxDecoration(
        color: theme.surfaces.base,
        border: Border(left: edge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hide case final onHide?)
            Container(
              key: const Key('sessions-heading'),
              padding: EdgeInsets.symmetric(
                vertical: space.rowInset,
                horizontal: space.sm,
              ),
              decoration: BoxDecoration(border: Border(bottom: edge)),
              child: Row(
                children: [
                  Container(
                    height: LayoutGeometry.paneHeader,
                    padding: EdgeInsets.symmetric(horizontal: space.inline),
                    decoration: BoxDecoration(
                      color: theme.surfaces.selected,
                      borderRadius: BorderRadius.circular(theme.radius.small),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.history, size: space.indent),
                        SizedBox(width: space.rowInset),
                        Text(
                          'Sessions',
                          style: theme.typography.material.labelLarge,
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    key: const Key('sessions-toggle'),
                    tooltip: 'Hide panel',
                    icon: Icon(Icons.view_sidebar_outlined, size: space.indent),
                    onPressed: onHide,
                    style: IconButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size.square(LayoutGeometry.paneHeader),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: entries.isEmpty
                ? Padding(
                    padding: EdgeInsets.all(space.xxl),
                    child: Text(
                      'No chats open here.',
                      textAlign: TextAlign.center,
                      style: muted,
                    ),
                  )
                : ListenableBuilder(
                    listenable: controller.projectActivity,
                    builder: (context, _) => ListView.builder(
                      key: PageStorageKey(
                        'sessions-${controller.selectedWorkspace}',
                      ),
                      padding: EdgeInsets.all(space.inline),
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        return _SessionRow(
                          key: ValueKey(entry.pane.id),
                          controller: controller,
                          entry: entry,
                          focused: focused == entry.pane.id,
                          statusWidth: width / 2,
                        );
                      },
                    ),
                  ),
          ),
          if (hide != null && entries.length > 1)
            Container(
              padding: EdgeInsets.symmetric(
                vertical: space.sm,
                horizontal: space.inline,
              ),
              decoration: BoxDecoration(border: Border(top: edge)),
              child: _ClippedLabel(
                '${entries.length} open chats in ${controller.folderName(controller.selectedWorkspace)}',
                style: muted,
              ),
            ),
        ],
      ),
    );
  }
}

typedef _Chat = ({PaneNode pane, LayoutTabNode tab, String location});

// Follow the tree once, retaining the whole split path for nested splits.
void _collectChats(
  List<_Chat> chats,
  LayoutTabNode tab,
  LayoutNode node,
  String location,
) {
  switch (node) {
    case PaneNode():
      if (node.kind == agentChatKind) {
        chats.add((pane: node, tab: tab, location: location));
      }
    case SplitNode():
      final horizontal = node.direction == SplitDirection.horizontal;
      _collectChats(
        chats,
        tab,
        node.first,
        '$location · ${horizontal ? 'left' : 'above'}',
      );
      _collectChats(
        chats,
        tab,
        node.second,
        '$location · ${horizontal ? 'right' : 'below'}',
      );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({
    super.key,
    required this.controller,
    required this.entry,
    required this.focused,
    required this.statusWidth,
  });
  final WorkbenchController controller;
  final _Chat entry;
  final bool focused;
  final double statusWidth;

  String? _unavailable(AgentLink link, String runtime) {
    // Losing a launch profile never stops a live chat.
    if (link.phase != AgentLinkPhase.ended || link.hostLost) return null;
    if (link.mismatch != null) return link.mismatch;
    if (controller.runtimeUnavailableReason(link.runtimeKind) != null) {
      return controller.connected
          ? '$runtime is not supported by this host.'
          : 'The host is not connected.';
    }
    final profiles = controller.runtimes?.profiles;
    if (profiles != null &&
        !profiles.any((p) => p.runtimeKind == link.runtimeKind)) {
      return '$runtime is not available on this host. Add a runtime profile.';
    }
    return switch (link.errorCode) {
      ErrorCode.noRuntimeProfile ||
      ErrorCode.profileUnavailable ||
      ErrorCode.executableNotFound ||
      ErrorCode.notExecutable => link.error,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    final type = theme.typography.material;
    final pane = entry.pane;
    final link = controller.agents.linkOf(pane.id)!;
    final runtime = WorkbenchController.runtimeLabel(link.runtimeKind);
    final title = controller.paneTitle(pane);
    // A chat usually gives its own title to the tab. Number the tabs so
    // identically titled chats are distinguishable even across tabs.
    final tabTitle = entry.tab.focusedPane == pane.id
        ? title
        : controller.tabTitle(entry.tab);
    final location = '$runtime · ${entry.location}';
    final why = _unavailable(link, runtime);
    final waiting = link.waitingCount;
    final status = switch (link.folderStatus) {
      _ when why != null => 'Unavailable',
      FolderAgentStatus.approval => 'Waiting for approval',
      FolderAgentStatus.delegated => 'Delegated work running',
      FolderAgentStatus.ompMayBeWorking => 'OMP may still be working',
      _ => link.statusLabel,
    };
    final radius = BorderRadius.circular(theme.radius.small);
    final dim = link.phase == AgentLinkPhase.ended;
    return Semantics(
      key: Key('session-${pane.id}'),
      button: true,
      selected: focused,
      child: Material(
        color: focused ? theme.surfaces.selected : theme.surfaces.base,
        borderRadius: radius,
        child: FocusOutline(
          builder: (node) => InkWell(
            focusNode: node,
            borderRadius: radius,
            onTap: () => controller.focusSession(pane.id),
            child: Stack(
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: space.rowInset,
                    vertical: space.sm,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.chat_bubble_outline,
                        size: space.indent,
                        color: theme.text.muted,
                      ),
                      SizedBox(width: space.inline),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ClippedLabel(
                              title,
                              style: type.bodyMedium?.copyWith(
                                color: dim
                                    ? theme.text.secondary
                                    : theme.text.primary,
                              ),
                            ),
                            _ClippedLabel(
                              tabTitle == title
                                  ? location
                                  : '$location · $tabTitle',
                              style: type.bodySmall?.copyWith(
                                color: theme.text.muted,
                              ),
                            ),
                            if (why != null)
                              Text(
                                why,
                                style: type.bodySmall?.copyWith(
                                  color: theme.status.error.foreground,
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(width: space.inline),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: statusWidth),
                        child: _SessionStatus(status: status, waiting: waiting),
                      ),
                    ],
                  ),
                ),
                if (focused)
                  Positioned(
                    left: 0,
                    top: space.sm,
                    bottom: space.sm,
                    width: space.tight,
                    child: ColoredBox(color: theme.accent),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ClippedLabel extends StatelessWidget {
  const _ClippedLabel(this.label, {required this.style});
  final String label;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    ),
  );
}

class _SessionStatus extends StatelessWidget {
  const _SessionStatus({required this.status, required this.waiting});
  final String status;
  final int waiting;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    final style = theme.typography.material.labelSmall;
    final error = status == 'Unavailable' || status == 'Failed';
    final active =
        waiting > 0 || status == 'Running' || status == 'Waiting for approval';
    final color = error
        ? theme.status.error.foreground
        : active
        ? theme.accent
        : theme.text.secondary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: space.rowInset,
            vertical: space.tight,
          ),
          decoration: BoxDecoration(
            color: error
                ? theme.status.error.background
                : active
                ? theme.accentSoft
                : status == 'Ended'
                ? null
                : theme.surfaces.raised,
            border: active || error
                ? null
                : Border.all(color: theme.edges.subtle),
            borderRadius: BorderRadius.circular(theme.radius.small),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (status == 'Running') ...[
                Icon(Icons.circle, size: space.rowInset, color: color),
                SizedBox(width: space.xs),
              ],
              Flexible(
                child: Text(status, style: style?.copyWith(color: color)),
              ),
            ],
          ),
        ),
        if (waiting > 0) ...[
          SizedBox(height: space.xs),
          Tooltip(
            message: '$waiting waiting',
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: space.rowInset,
                vertical: space.tight,
              ),
              decoration: BoxDecoration(
                color: theme.accent,
                borderRadius: BorderRadius.circular(theme.radius.pill),
              ),
              child: Text(
                '$waiting',
                style: style?.copyWith(color: theme.text.onAccent),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
