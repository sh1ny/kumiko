import 'dart:async';

import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'agent/agent_controller.dart';
import 'project_create_dialog.dart';
import 'project_forget_dialog.dart';
import 'panel_edge.dart' show panelWithEdge;
import 'project_header.dart';
import 'project_status.dart';
import 'theme/focus_outline.dart';
import 'theme/kumiko_theme.dart';
import 'workbench_controller.dart';
import 'workbench_page.dart' show showCleanupList;

class ProjectSidebar extends StatefulWidget {
  const ProjectSidebar({
    super.key,
    required this.controller,
    required this.rail,
    required this.width,
    this.onRail,
    this.railFocus,
    this.railSelected = false,
    this.onCollapse,
    this.onChosen,
    this.edge,
  });

  final WorkbenchController controller;

  /// Shows only the rail: collapsed, or not fitting beside the centre.
  final bool rail;
  final double width;

  /// The rail button: expands the sidebar or opens it over the centre.
  final VoidCallback? onRail;
  final FocusNode? railFocus;

  /// The sidebar floats over the centre from this rail.
  final bool railSelected;

  /// The Collapse sidebar button; null saves the collapsed state.
  final VoidCallback? onCollapse;

  /// Called after the user chooses a folder or Scratch, even the one
  /// already shown, so a floating sidebar can close.
  final VoidCallback? onChosen;

  /// The resize edge, drawn over the panel's inner side.
  final Widget? edge;

  @override
  State<ProjectSidebar> createState() => _ProjectSidebarState();
}

// Only the saved, bounded part of the tree. Discovery rows stay in ProjectPages.
class _Project {
  _Project(this.repository, this.pages);

  final String? repository;
  final ProjectPages? pages;
  final members = <WorkspaceRecord>[];
  final checkouts = <String, WorkspaceRecord>{};
  final folders = <String, List<WorkspaceRecord>>{};
  WorkspaceRecord? main;
  String? mainHandle;

  WorkspaceRecord get owner => main ?? members.first;

  void add(WorkspaceRecord row, ProjectMembership? placement) {
    members.add(row);
    switch (placement?.kind) {
      case null || ProjectRowKind.standalone:
        main = row;
      case ProjectRowKind.main:
        main = row;
        mainHandle = placement!.checkout;
      case ProjectRowKind.worktree:
        checkouts[placement!.checkout!] = row;
      case ProjectRowKind.folder:
        (folders[placement!.checkout!] ??= []).add(row);
    }
  }
}

typedef _Fold = (String repository, String? checkout);

class _ProjectSidebarState extends State<ProjectSidebar> {
  final _folded = <_Fold>{};
  final _target = GlobalKey();

  /// Runs [choose], then reports the choice once it has finished: a folder
  /// that still has to be opened reports when the host has answered, so
  /// the floating panel hands focus to the view the open produced.
  Future<void> _chose(FutureOr<void> Function() choose) async {
    final done = choose();
    if (done is Future<void>) await done;
    if (mounted) widget.onChosen?.call();
  }

  String? _revealing;
  WorkbenchController get controller => widget.controller;

  void _toggle(_Fold fold) => setState(() {
    if (!_folded.remove(fold)) _folded.add(fold);
  });

  void _reveal(String id) {
    if (!mounted) return;
    final row = controller.workspace(id);
    if (row == null) return;
    final placement = controller.displayMembership(row);
    setState(() {
      if (placement?.repository case final repository?) {
        _folded.remove((repository, null));
        _folded.remove((repository, placement!.checkout));
      }
      _revealing = id;
    });
    controller.selectWorkspace(id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _revealing != id) return;
      _revealing = null;
      final context = _target.currentContext;
      if (context != null) unawaited(Scrollable.ensureVisible(context));
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    final collapsed = widget.rail;
    return SizedBox(
      key: collapsed ? null : const Key('sidebar'),
      width: widget.width,
      child: Material(
        color: collapsed ? theme.surfaces.sunken : theme.surfaces.base,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(
                color: theme.edges.subtle,
                width: space.hairline,
              ),
            ),
          ),
          child: IconButtonTheme(
            data: IconButtonThemeData(
              style: Theme.of(context).iconButtonTheme.style?.copyWith(
                minimumSize: WidgetStatePropertyAll(Size.square(space.xxl)),
                padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            child: switch (widget.edge) {
              final edge? => panelWithEdge(
                panel: collapsed ? _collapsed(theme) : _expanded(theme),
                edge: edge,
                right: true,
              ),
              null => collapsed ? _collapsed(theme) : _expanded(theme),
            },
          ),
        ),
      ),
    );
  }

  Widget _collapsed(KumikoTheme theme) => Align(
    alignment: Alignment.topCenter,
    child: Padding(
      padding: EdgeInsets.only(top: theme.spacing.rowInset),
      child: ListenableBuilder(
        key: const Key('expand-approval-watch'),
        listenable: controller.projectActivity,
        builder: (context, _) {
          final count = controller.waitingTotal;
          final waiting = count > 0 || controller.hasWaitingApproval;
          return KeyedSubtree(
            key: const Key('collapse'),
            child: IconButton(
              key: const Key('expand-sidebar'),
              tooltip: !waiting
                  ? 'Expand sidebar'
                  : count > 1
                  ? 'Expand sidebar. $count requests are waiting for approval.'
                  : 'Expand sidebar. A chat is waiting for approval.',
              focusNode: widget.railFocus,
              isSelected: widget.railSelected,
              style: widget.railSelected
                  ? IconButton.styleFrom(
                      backgroundColor: theme.surfaces.selected,
                    )
                  : null,
              onPressed:
                  widget.onRail ?? () => controller.setSidebarCollapsed(false),
              icon: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: theme.spacing.xs,
                children: [
                  Icon(Icons.vertical_split_outlined, size: theme.spacing.icon),
                  if (waiting)
                    KeyedSubtree(
                      key: const Key('expand-approval'),
                      child: count == 0
                          ? Icon(
                              Icons.front_hand_outlined,
                              size: theme.spacing.icon,
                              color: theme.accent,
                            )
                          : _Count(count),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _expanded(KumikoTheme theme) {
    final space = theme.spacing;
    final projects = <(String?, String?), _Project>{};
    final labels = <String>{'Scratch'};
    final duplicates = <String>{};
    for (final row in controller.workspaces) {
      final placement = controller.displayMembership(row);
      final repo = placement?.repository;
      final key = (repo, repo == null ? row.id : null);
      final project = projects[key] ??= _Project(
        repo,
        repo == null ? null : controller.projectPages(repo),
      );
      project.add(row, placement);
      if (!labels.add(placement?.relativePath ?? row.label)) {
        duplicates.add(placement?.relativePath ?? row.label);
      }
    }
    _folded.removeWhere((fold) {
      final project = projects[(fold.$1, null)];
      return project == null ||
          (fold.$2 != null && !project.folders.containsKey(fold.$2));
    });
    final sectionStyle = theme.typography.material.labelSmall!.copyWith(
      color: theme.text.muted,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(space.md, space.md, space.sm, space.xs),
          child: Row(
            children: [
              Expanded(child: Text('Projects', style: sectionStyle)),
              IconButton(
                tooltip: 'Open folder',
                icon: Icon(Icons.add_rounded, size: space.icon),
                onPressed: controller.openFolder,
              ),
              IconButton(
                key: const Key('collapse'),
                tooltip: 'Collapse sidebar',
                icon: Icon(Icons.vertical_split_outlined, size: space.icon),
                onPressed:
                    widget.onCollapse ??
                    () => controller.setSidebarCollapsed(true),
              ),
            ],
          ),
        ),
        Expanded(
          child: CustomScrollView(
            key: const PageStorageKey('project-tree'),
            primary: false,
            slivers: [
              if (projects.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(space.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: space.sm,
                      children: [
                        Text(
                          'No projects yet.',
                          style: theme.typography.material.bodySmall!.copyWith(
                            color: theme.text.muted,
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: controller.openFolder,
                          icon: Icon(Icons.folder_outlined, size: space.icon),
                          label: const Text('Open folder'),
                        ),
                      ],
                    ),
                  ),
                ),
              for (final project in projects.values)
                ..._project(project, duplicates),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    space.md,
                    space.md,
                    space.md,
                    space.xs,
                  ),
                  child: Text('Outside projects', style: sectionStyle),
                ),
              ),
              SliverToBoxAdapter(
                child: _Tile(
                  key: const Key('scratch'),
                  label: 'Scratch',
                  tooltip: controller.scratchPath ?? 'Scratch',
                  selected:
                      controller.notOpened == null &&
                      controller.selectedWorkspace == null,
                  icon: Icons.description_outlined,
                  onTap: () => _chose(controller.selectScratch),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Iterable<Widget> _project(_Project project, Set<String> duplicates) sync* {
    final repo = project.repository;
    final pages = project.pages;
    final main = project.main;
    final discoveredMain = main == null ? pages?.mainCheckout : null;
    final mainHandle = project.mainHandle ?? discoveredMain?.handle;
    final fold = repo == null ? null : (repo, null);
    final folded = _folded.contains(fold);
    final hidden = folded
        ? project.members.where((row) => row != main).toList()
        : const <WorkspaceRecord>[];
    final roots = {...project.checkouts.keys, ...project.folders.keys}
      ..remove(mainHandle);
    final savedChildren =
        roots.length +
        project.members.length -
        project.checkouts.length -
        (main == null ? 0 : 1);
    // The host lists the main and each saved checkout too. Only count the
    // additional discoveries, never their matched saved rows a second time.
    final extra = (pages?.itemCount ?? 0) - roots.length - 1;
    final count = savedChildren + (extra > 0 ? extra : 0);
    final rows = <Widget>[
      _row(
        project,
        duplicates,
        row: main,
        entry: discoveredMain,
        depth: 0,
        fold: fold,
        hidden: hidden,
        hiddenCount: folded ? count : 0,
      ),
    ];
    if (!folded && repo != null) {
      for (final folder
          in project.folders[mainHandle] ?? const <WorkspaceRecord>[]) {
        rows.add(_row(project, duplicates, row: folder, depth: 1));
      }
      for (final handle in roots) {
        final checkout = project.checkouts[handle];
        final folders = project.folders[handle] ?? const <WorkspaceRecord>[];
        final nestedFold = folders.isEmpty ? null : (repo, handle);
        final nestedFolded = _folded.contains(nestedFold);
        ProjectListEntry? parent;
        String? path;
        if (checkout == null) {
          final folder = folders.first;
          path = checkoutPath(folder, controller.displayMembership(folder)!);
          if (pages != null) {
            parent = controller.parentEntry(pages, folder, path);
          }
        }
        rows.add(
          _row(
            project,
            duplicates,
            row: checkout,
            entry: parent,
            path: path,
            depth: 1,
            fold: nestedFold,
            hidden: nestedFolded ? folders : const [],
            hiddenCount: nestedFolded ? folders.length : 0,
          ),
        );
        if (!nestedFolded) {
          for (final folder in folders) {
            rows.add(_row(project, duplicates, row: folder, depth: 2));
          }
        }
      }
    }
    // A delegate's first child can be laid out just to estimate the scroll
    // extent. Put saved rows there, never a request for another Git page.
    final discoveries = folded || pages == null
        ? 0
        : pages.error != null
        ? 1
        : pages.itemCount;
    yield SliverList.builder(
      key: ValueKey((repo, repo == null ? project.owner.id : null)),
      itemCount: 1 + discoveries,
      itemBuilder: (context, index) {
        if (index == 0) return Column(children: rows);
        if (pages!.error case final error?) {
          return TextButton.icon(
            icon: const Icon(Icons.refresh),
            label: Text('$error Check again'),
            onPressed: () => controller.checkAgain(project.owner.id),
          );
        }
        final entry = pages.entryAt(index - 1);
        if (entry == null) {
          unawaited(pages.load(index - 1));
          return Padding(
            padding: EdgeInsets.all(KumikoTheme.of(context).spacing.sm),
            child: const Text('Loading worktrees…'),
          );
        }
        if (entry.main ||
            entry.savedId != null ||
            roots.contains(entry.handle)) {
          return const SizedBox.shrink();
        }
        return _row(project, duplicates, entry: entry, depth: 1);
      },
    );
    if (!folded && canStartWorktree(controller, project.owner)) {
      yield SliverToBoxAdapter(
        child: NewWorktreeButton(controller: controller, owner: project.owner),
      );
    }
  }

  // Parent context only disambiguates names. It must not group nested repos.
  String _parentLabel(String path) {
    final paths = projectPathContext(path);
    final parent = paths.dirname(path);
    String? enclosing;
    for (final other in controller.workspaces) {
      if (other.membership?.repository != null &&
          other.membership?.kind != ProjectRowKind.folder &&
          (enclosing == null || other.path.length > enclosing.length) &&
          paths.isWithin(other.path, path)) {
        enclosing = other.path;
      }
    }
    return enclosing == null
        ? paths.basename(parent)
        : paths.relative(parent, from: paths.dirname(enclosing));
  }

  Widget _row(
    _Project project,
    Set<String> duplicates, {
    required int depth,
    WorkspaceRecord? row,
    ProjectListEntry? entry,
    String? path,
    _Fold? fold,
    List<WorkspaceRecord> hidden = const [],
    int hiddenCount = 0,
  }) {
    final placement = row == null ? null : controller.displayMembership(row);
    path ??= row?.path ?? entry?.path;
    final paths = path == null ? null : projectPathContext(path);
    final label =
        placement?.relativePath ??
        row?.label ??
        (path == null ? 'Main checkout' : paths!.basename(path));
    final id =
        row?.id ?? entry?.handle ?? fold?.$2 ?? 'main-${project.repository}';
    final folded = _folded.contains(fold);
    final notOpened = controller.notOpened;
    final selected = notOpened == null
        ? row != null && controller.selectedWorkspace == row.id
        : entry != null && notOpened.entry.handle == entry.handle;
    final inside =
        folded &&
        (notOpened != null
            ? depth == 0 &&
                  !selected &&
                  notOpened.repository == project.repository
            : hidden.any((child) => child.id == controller.selectedWorkspace));
    final availability = row == null
        ? null
        : controller.effectiveAvailability(row);
    final unavailable = availability == Availability.unavailable;
    final missing = row?.reason == ErrorCode.targetUnavailable;
    final detached =
        (entry?.commit ?? row?.membership?.commit) != null &&
        (entry?.branch ?? row?.membership?.branch) == null;
    final blocked = entry == null || entry.bare || entry.reason != null;
    final tag = switch (availability) {
      Availability.checking => 'checking',
      Availability.unavailable => missing ? 'not found' : 'not checked',
      _ when entry?.bare == true => 'no main folder',
      _ when entry?.reason != null => 'missing',
      _ when detached => 'detached',
      _ => null,
    };
    final tooltip = [
      label,
      ?path,
      if (row != null && availability != Availability.available)
        ?controller.launchBlockedReason(row.id),
      ?entry?.reason,
      if (entry?.bare == true)
        'A bare repository: only its worktrees can be opened.'
      else if (entry != null && !blocked)
        'Not opened yet. Kumiko stores nothing for it until you open it.',
      if (inside)
        'Selected inside: ${notOpened?.entry.path ?? controller.workspace(controller.selectedWorkspace!)?.path}',
    ].join('\n');
    // A project may have no saved main. Its group actions normally live on
    // the first saved member; keep them accessible when that row is folded.
    final actionRow = row ?? (depth == 0 && folded ? project.owner : null);
    final menu = actionRow != null
        ? ProjectActions(
            controller: controller,
            row: actionRow,
            owner: project.owner,
            folded: folded,
            reveal: _reveal,
          )
        : entry != null
        ? DiscoveryActions(
            controller: controller,
            owner: project.owner,
            pages: project.pages!,
            entry: entry,
          )
        : null;
    final result = ListenableBuilder(
      key: Key('ws-status-watch-$id'),
      listenable: controller.projectActivity,
      builder: (context, _) {
        final own = row == null ? null : controller.projectStatus(row.id);
        final children = hidden.isEmpty
            ? null
            : controller.hiddenStatus(hidden.map((child) => child.id));
        return _Tile(
          key: row == null ? Key('discovery-$id') : Key('ws-$id'),
          label: label,
          tooltip: tooltip,
          selected: selected,
          sub: duplicates.contains(label) && path != null
              ? _parentLabel(path)
              : null,
          depth: depth,
          icon: entry != null || placement?.kind == ProjectRowKind.worktree
              ? Icons.account_tree_outlined
              : Icons.folder_outlined,
          muted: unavailable || entry != null,
          inside: inside,
          folded: folded,
          onFold: fold == null ? null : () => _toggle(fold),
          onTap: row != null
              ? () => _chose(() => controller.selectWorkspace(row.id))
              : blocked
              ? null
              : () => _chose(
                  () => controller.openDiscovery(project.pages!, entry),
                ),
          id: id,
          own: own,
          hidden: children,
          hiddenCount: hiddenCount,
          tag: tag,
          checking: availability == Availability.checking,
          check: unavailable ? () => controller.checkAgain(row!.id) : null,
          cleanup: row != null && row.cleanup.groups > 0
              ? () => showCleanupList(context, controller, row.id)
              : null,
          menu: menu,
        );
      },
    );
    return _revealing != null && row?.id == _revealing
        ? KeyedSubtree(key: _target, child: result)
        : result;
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.label,
    required this.tooltip,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.id,
    this.sub,
    this.depth = 0,
    this.muted = false,
    this.inside = false,
    this.folded = false,
    this.onFold,
    this.own,
    this.hidden,
    this.hiddenCount = 0,
    this.tag,
    this.checking = false,
    this.check,
    this.cleanup,
    this.menu,
  });

  final String label;
  final String tooltip;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;
  final String? id;
  final String? sub;
  final int depth;
  final bool muted;
  final bool inside;
  final bool folded;
  final VoidCallback? onFold;
  final ProjectStatus? own;
  final ProjectStatus? hidden;
  final int hiddenCount;
  final String? tag;
  final bool checking;
  final VoidCallback? check;
  final VoidCallback? cleanup;
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    final type = theme.typography;
    final secondary = type.material.labelSmall!.copyWith(
      color: theme.text.muted,
    );
    final radius = BorderRadius.circular(theme.radius.small);
    final fill = selected
        ? theme.surfaces.selected
        : inside
        ? theme.surfaces.attention
        : theme.surfaces.base;
    final content = Row(
      spacing: space.xs,
      children: [
        if (onFold != null)
          IconButton(
            key: Key('fold-$id'),
            tooltip: folded
                ? 'Show worktrees and folders'
                : 'Hide worktrees and folders',
            icon: Icon(
              folded ? Icons.chevron_right : Icons.expand_more,
              size: space.icon,
            ),
            onPressed: onFold,
          )
        else
          SizedBox.square(
            dimension: space.xxl,
            child: Icon(icon, size: space.lg, color: theme.text.muted),
          ),
        Expanded(
          child: Tooltip(
            message: tooltip,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: space.rowInset),
              child: _details(theme, secondary),
            ),
          ),
        ),
        if (check != null)
          IconButton(
            key: Key('check-$id'),
            tooltip: 'Check again',
            onPressed: check,
            icon: Icon(Icons.refresh, size: space.lg),
          ),
        ?menu,
      ],
    );
    return Stack(
      children: [
        if (selected || inside)
          Positioned(
            key: inside ? Key('selected-inside-$id') : null,
            left: 0,
            top: space.rowInset,
            bottom: space.rowInset,
            child: Container(width: space.tight, color: theme.accent),
          ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: space.rowInset),
          child: Material(
            color: fill,
            borderRadius: radius,
            child: Semantics(
              selected: selected,
              child: FocusOutline(
                builder: (node) => InkWell(
                  borderRadius: radius,
                  focusNode: node,
                  onTap: onTap,
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: space.xs + depth * (space.indent + space.sm),
                      right: space.xs,
                    ),
                    child: content,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _details(KumikoTheme theme, TextStyle secondary) {
    final space = theme.spacing;
    final type = theme.typography;
    final status = own?.status;
    final waiting = own?.waiting ?? 0;
    final working = own?.working ?? 0;
    final name = depth == 0 ? type.material.labelLarge! : type.mono;
    final error = secondary.copyWith(color: theme.status.error.foreground);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          spacing: space.xs,
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: name.copyWith(
                  color: muted ? theme.text.secondary : theme.text.primary,
                ),
              ),
            ),
            if (sub != null)
              Flexible(
                child: Text(
                  sub!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: secondary,
                ),
              ),
            if (working > 0)
              Tooltip(
                message: _workingLabel(working),
                child: _Dot(key: Key('ws-working-$id')),
              ),
            if (waiting > 0)
              Tooltip(
                message: '$waiting waiting here',
                child: _Count(waiting, key: Key('ws-waiting-$id')),
              ),
            if (folded && hiddenCount > 0) _hidden(theme),
            if (checking)
              SizedBox.square(
                dimension: space.inline,
                child: CircularProgressIndicator(strokeWidth: space.tight),
              ),
            if (tag != null && check == null)
              Flexible(
                child: Text(
                  tag!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: secondary,
                ),
              ),
          ],
        ),
        if (status != null)
          Tooltip(
            key: Key('ws-status-$id'),
            message: status.label,
            child: Text(
              status.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: secondary.copyWith(
                color: switch (status) {
                  FolderAgentStatus.failed => theme.status.error.foreground,
                  FolderAgentStatus.stoppedOrUnknown => theme.text.secondary,
                  _ => theme.status.warning.foreground,
                },
              ),
            ),
          ),
        if (check != null) Text(tag!, style: error),
        if (cleanup != null)
          FocusOutline(
            builder: (node) => InkWell(
              key: Key('badge-$id'),
              focusNode: node,
              onTap: cleanup,
              child: Text(
                'Cleanup unresolved',
                style: error.copyWith(decoration: TextDecoration.underline),
              ),
            ),
          ),
      ],
    );
  }

  Widget _hidden(KumikoTheme theme) {
    final space = theme.spacing;
    final waiting = hidden?.waiting ?? 0;
    final working = hidden?.working ?? 0;
    final style = theme.typography.material.labelSmall!;
    if (waiting == 0 && working == 0) {
      return Tooltip(
        message: '$hiddenCount hidden rows',
        child: Text(
          '+$hiddenCount',
          style: style.copyWith(color: theme.text.muted),
        ),
      );
    }
    final detail = [
      if (waiting > 0) '$waiting waiting',
      if (working > 0) _workingLabel(working),
    ].join(', ');
    return Tooltip(
      message: 'In folded rows: $detail',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(theme.radius.pill),
          border: Border.all(
            color: waiting > 0 ? theme.accent : theme.edges.strong,
            width: space.hairline,
          ),
        ),
        padding: EdgeInsets.only(left: space.tight, right: space.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: space.tight,
          children: [
            Icon(Icons.chevron_right, size: space.md, color: theme.text.muted),
            if (working > 0) _Dot(key: Key('hidden-working-$id')),
            if (waiting > 0)
              Text(
                '$waiting',
                key: Key('hidden-waiting-$id'),
                style: style.copyWith(color: theme.accent),
              ),
          ],
        ),
      ),
    );
  }
}

String _workingLabel(int count) =>
    '$count ${count == 1 ? 'agent' : 'agents'} working';

class _Dot extends StatelessWidget {
  const _Dot({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    return SizedBox.square(
      dimension: theme.spacing.sm,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.status.warning.foreground,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.count, {super.key});
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: theme.spacing.xs,
        vertical: theme.spacing.hairline,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(theme.radius.pill),
        color: theme.accent,
      ),
      child: Text(
        '$count',
        style: theme.typography.material.labelSmall!.copyWith(
          color: theme.text.onAccent,
        ),
      ),
    );
  }
}
