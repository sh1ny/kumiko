import 'dart:async';

import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'layout_geometry.dart';
import 'project_sessions.dart';
import 'theme/kumiko_theme.dart';
import 'workbench_controller.dart';

// Host paths are absolute. Relative folder names in the protocol, on the
// other hand, always use forward slashes, including on Windows.
p.Context projectPathContext(String path) =>
    path.startsWith('/') ? p.posix : p.windows;

String checkoutPath(WorkspaceRecord row, ProjectMembership membership) {
  final relative = membership.relativePath;
  if (relative == null) return row.path;
  final paths = projectPathContext(row.path);
  var root = row.path;
  for (final _ in p.posix.split(relative)) {
    root = paths.dirname(root);
  }
  return root;
}

/// Describes the selection independently of which sidebar rows are visible.
class ProjectHeader extends StatelessWidget {
  const ProjectHeader({super.key, required this.controller});

  final WorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    final space = tokens.spacing;
    final id = controller.selectedWorkspace;
    final row = id == null ? null : controller.workspace(id);
    final preview = controller.notOpened;
    final selected = preview == null && row != null;
    final identity = _Identity(controller: controller, row: row);
    final activity = selected
        ? _Activity(controller: controller, row: row)
        : null;
    return Container(
      key: const Key('project-header'),
      constraints: const BoxConstraints(
        minHeight: LayoutGeometry.projectHeader,
      ),
      padding: EdgeInsets.fromLTRB(
        space.lg,
        space.rowInset,
        space.md,
        space.rowInset,
      ),
      decoration: BoxDecoration(
        color: tokens.surfaces.base,
        border: Border(bottom: BorderSide(color: tokens.edges.subtle)),
      ),
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, bounds) {
                if (bounds.maxWidth < LayoutGeometry.projectHeaderCompact) {
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        identity,
                        if (activity != null) ...[_Separator(), activity],
                      ],
                    ),
                  );
                }
                if (activity == null) return identity;
                if (bounds.maxWidth < LayoutGeometry.projectHeaderWide) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      identity,
                      SizedBox(height: space.xs),
                      activity,
                    ],
                  );
                }
                return Row(
                  children: [
                    Flexible(child: identity),
                    _Separator(),
                    activity,
                  ],
                );
              },
            ),
          ),
          if (selected || preview != null) const SessionsRestoreButton(),
        ],
      ),
    );
  }
}

class _Identity extends StatelessWidget {
  const _Identity({required this.controller, required this.row});

  final WorkbenchController controller;
  final WorkspaceRecord? row;

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    final space = tokens.spacing;
    final preview = controller.notOpened;
    final entry = preview?.entry;
    final current = preview == null ? row : null;
    final availability = current == null
        ? null
        : controller.effectiveAvailability(current);
    final placement =
        current == null || availability == Availability.unavailable
        ? null
        : controller.displayMembership(current);
    final repository = preview?.repository ?? placement?.repository;
    final checked = availability == Availability.available
        ? current?.membership
        : null;
    final branch = entry?.branch ?? checked?.branch;
    final commit = entry?.commit ?? checked?.commit;
    final unborn = entry?.unborn ?? checked?.unborn ?? false;
    final path = entry?.path ?? current?.path ?? controller.scratchPath;
    final paths = path == null ? null : projectPathContext(path);
    String? checkout;
    String? inside;
    String? fullPath;
    String title;
    if (repository == null) {
      title = current?.label ?? 'Scratch';
      fullPath = path;
    } else {
      // Project identity comes only from the host's grouping. The physical
      // path is used for the optional "inside" hint, never to group rows.
      final root = entry?.path ?? checkoutPath(current!, placement!);
      String? main;
      WorkspaceRecord? parent;
      for (final other in controller.workspaces) {
        final member = controller.displayMembership(other);
        if (member?.repository == repository) {
          if (member?.kind == ProjectRowKind.main) main = other.path;
        } else if (other.membership?.repository != null &&
            other.membership?.kind != ProjectRowKind.folder &&
            (parent == null || other.path.length > parent.path.length) &&
            paths!.isWithin(other.path, root)) {
          parent = other;
        }
        if (current != null &&
            other.id != current.id &&
            other.label == current.label) {
          fullPath = path;
        }
      }
      if (main == null && placement?.kind != ProjectRowKind.main) {
        // A linked folder can be the only saved row, even on a restart
        // with the sidebar collapsed. Only page zero is needed for its title.
        final pages = controller.projectPages(repository);
        main = pages?.mainCheckout?.path;
        if (pages != null &&
            main == null &&
            pages.itemCount > 0 &&
            pages.entryAt(0) == null) {
          unawaited(pages.load(0));
        }
      }
      title = paths!.basename(main ?? root);
      if (main != null && !paths.equals(main, root)) {
        checkout = paths.basename(root);
      }
      if (parent != null) {
        inside = parent.label;
        fullPath = path;
      }
    }
    final mono = tokens.typography.mono;
    final muted = tokens.typography.material.bodySmall!.copyWith(
      color: tokens.text.muted,
    );
    final shortCommit = commit != null && commit.length > 7
        ? commit.substring(0, 7)
        : commit;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: _Label(title, style: tokens.typography.material.titleMedium),
        ),
        for (final part in [?checkout, ?placement?.relativePath]) ...[
          Icon(Icons.chevron_right, size: space.icon, color: tokens.text.muted),
          Flexible(child: _Label(part, style: mono)),
        ],
        if (fullPath != null) ...[
          SizedBox(width: space.inline),
          Flexible(
            flex: 2,
            child: _Label(
              fullPath,
              style: mono.copyWith(color: tokens.text.muted),
            ),
          ),
        ],
        if (inside != null) ...[
          SizedBox(width: space.inline),
          Flexible(child: _Tag('inside $inside')),
        ],
        if (branch != null || commit != null) ...[
          _Separator(),
          Icon(
            Icons.account_tree_outlined,
            size: space.indent,
            color: tokens.text.muted,
          ),
          SizedBox(width: space.rowInset),
          if (branch == null) ...[
            Text('detached at', style: muted),
            SizedBox(width: space.rowInset),
          ],
          Flexible(
            child: _Label(
              branch ?? shortCommit!,
              key: const Key('header-branch'),
              tooltip: branch ?? commit,
              style: mono,
            ),
          ),
          if (unborn) ...[
            SizedBox(width: space.rowInset),
            Text('no commits yet', style: muted),
          ],
        ] else if (checked?.kind == ProjectRowKind.standalone) ...[
          _Separator(),
          Text('No repository', style: muted),
        ],
        if (preview != null) ...[
          SizedBox(width: space.inline),
          const _Tag('not opened'),
        ] else if (availability == Availability.checking) ...[
          _Separator(),
          const _Tag('Checking repository', accent: true, checking: true),
        ] else if (availability == Availability.unavailable) ...[
          _Separator(),
          _Tag(
            current?.reason == ErrorCode.targetUnavailable
                ? 'folder not found'
                : 'repository not checked',
            error: true,
          ),
        ],
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, {super.key, this.style, this.tooltip});

  final String text;
  final TextStyle? style;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip ?? text,
    child: Text(
      text,
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

class _Separator extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    return Container(
      margin: EdgeInsets.symmetric(horizontal: tokens.spacing.inline),
      height: tokens.spacing.icon,
      width: tokens.spacing.hairline,
      color: tokens.edges.subtle,
    );
  }
}

class _Activity extends StatelessWidget {
  const _Activity({required this.controller, required this.row});

  final WorkbenchController controller;
  final WorkspaceRecord row;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller.projectActivity,
    builder: (context, _) {
      final tokens = KumikoTheme.of(context);
      final space = tokens.spacing;
      final status = controller.projectStatus(row.id);
      final working = status.working;
      final waiting = status.waiting;
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (working > 0) ...[
              Icon(Icons.circle, size: space.sm, color: tokens.accent),
              SizedBox(width: space.rowInset),
            ],
            Text(
              working == 0
                  ? 'No agents working'
                  : '$working ${working == 1 ? 'agent' : 'agents'} working',
              key: const Key('header-working'),
              style: tokens.typography.material.bodySmall!.copyWith(
                color: working == 0 ? tokens.text.muted : tokens.text.primary,
              ),
            ),
            if (waiting > 0) ...[
              SizedBox(width: space.inline),
              _Tag(
                '$waiting waiting',
                key: const Key('header-waiting'),
                accent: true,
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _Tag extends StatelessWidget {
  const _Tag(
    this.label, {
    super.key,
    this.error = false,
    this.accent = false,
    this.checking = false,
  });

  final String label;
  final bool error;
  final bool accent;
  final bool checking;

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    final space = tokens.spacing;
    final color = error
        ? tokens.status.error.foreground
        : accent
        ? tokens.accent
        : tokens.text.secondary;
    final text = _Label(
      label,
      style: tokens.typography.material.labelSmall!.copyWith(color: color),
    );
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: space.rowInset,
        vertical: space.tight,
      ),
      decoration: BoxDecoration(
        color: error
            ? tokens.status.error.background
            : accent
            ? tokens.accentSoft
            : tokens.surfaces.base,
        border: Border.all(color: tokens.edges.subtle),
        borderRadius: BorderRadius.circular(tokens.radius.small),
      ),
      child: checking
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: space.inline,
                  child: CircularProgressIndicator(strokeWidth: space.tight),
                ),
                SizedBox(width: space.xs),
                text,
              ],
            )
          : text,
    );
  }
}
