import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'layout_geometry.dart';
import 'project_create_dialog.dart';
import 'theme/focus_outline.dart';
import 'theme/kumiko_theme.dart';
import 'workbench_controller.dart';

/// The saved row's menu. Only the project owner offers group removal. The
/// sidebar owns folding and selection, including revealing a hidden blocker.
class ProjectActions extends StatelessWidget {
  const ProjectActions({
    super.key,
    required this.controller,
    required this.row,
    required this.owner,
    required this.folded,
    required this.reveal,
  });

  final WorkbenchController controller;
  final WorkspaceRecord row;
  final WorkspaceRecord owner;
  final bool folded;
  final ValueChanged<String> reveal;

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
    key: Key('project-menu-${row.id}'),
    tooltip: 'Actions for ${row.label}',
    icon: Icon(Icons.more_horiz, size: KumikoTheme.of(context).spacing.icon),
    itemBuilder: _items,
    onSelected: (action) => action(),
  );

  List<PopupMenuEntry<VoidCallback>> _items(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    final small = Theme.of(context).textTheme.bodySmall;
    final child = row.id != owner.id;
    final plan = child ? null : controller.projectRemoval(row.id);
    final blockers = plan?.blockers;
    final String? why;
    if (child) {
      why =
          "Saved folders leave with their project. Use ${owner.label}'s menu.";
    } else if (plan == null) {
      why = controller.removingProject
          ? 'A project is being removed.'
          : 'Wait for Kumiko to finish checking this project.';
    } else if (plan.blockers.isNotEmpty) {
      final pending = plan.blockers.any((b) => b.pending > 0);
      why = pending
          ? 'Wait for launches to finish and close the tabs in these rows first:'
          : 'Close the tabs in these rows first:';
    } else {
      why = null;
    }
    return [
      ThemedPopupMenuItem<VoidCallback>(
        enabled: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(row.label, style: tokens.typography.strong),
            Text(row.path, style: small),
          ],
        ),
      ),
      const PopupMenuDivider(),
      if (canStartWorktree(controller, row) &&
          (!child || row.membership!.kind == ProjectRowKind.worktree))
        _newWorktree(
          context,
          owner,
          row.membership!.branch,
          fromBranch: row.membership!.kind == ProjectRowKind.worktree,
        ),
      _checkAgain(context, controller, row),
      const PopupMenuDivider(),
      ThemedPopupMenuItem<VoidCallback>(
        key: Key('remove-${row.id}'),
        enabled: why == null,
        value: plan == null ? null : () => _confirm(context, plan),
        child: Row(
          children: [
            Icon(Icons.close, size: tokens.spacing.icon),
            SizedBox(width: tokens.spacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Remove from Kumiko'),
                  if (why != null) Text(why, style: small),
                ],
              ),
            ),
          ],
        ),
      ),
      if (blockers != null)
        for (final blocker in blockers)
          ThemedPopupMenuItem<VoidCallback>(
            key: Key('blocker-${blocker.row.id}'),
            value: () {
              if (controller.workspace(blocker.row.id) != null) {
                reveal(blocker.row.id);
              }
            },
            child: Tooltip(
              message: blocker.row.path,
              child: Row(
                children: [
                  SizedBox(width: tokens.spacing.indent),
                  _FolderIcon(blocker.row),
                  SizedBox(width: tokens.spacing.sm),
                  Expanded(
                    child: Text(
                      blocker.row.label,
                      style: tokens.typography.mono,
                    ),
                  ),
                  SizedBox(width: tokens.spacing.sm),
                  Flexible(
                    child: Text(
                      [
                        if (blocker.tabs > 0)
                          '${blocker.tabs} ${blocker.tabs == 1 ? 'tab' : 'tabs'}',
                        if (blocker.pending > 0)
                          '${blocker.pending} pending ${blocker.pending == 1 ? 'launch' : 'launches'}',
                        if (folded && blocker.row.id != owner.id) 'folded',
                      ].join(' · '),
                      style: small,
                    ),
                  ),
                ],
              ),
            ),
          ),
    ];
  }

  Future<void> _confirm(BuildContext context, ProjectRemoval plan) async {
    // Use the very same snapshot for the list, warnings and eventual recheck.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _ForgetDialog(name: owner.label, plan: plan),
    );
    if (confirmed == true && context.mounted) {
      await controller.forgetProject(plan);
    }
  }
}

/// Opening is the only action here that spends a saved folder slot.
class DiscoveryActions extends StatelessWidget {
  const DiscoveryActions({
    super.key,
    required this.controller,
    required this.owner,
    required this.pages,
    required this.entry,
  });

  final WorkbenchController controller;
  final WorkspaceRecord owner;
  final ProjectPages pages;
  final ProjectListEntry entry;

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    final small = Theme.of(context).textTheme.bodySmall;
    final label = entry.branch ?? entry.path!;
    final available =
        controller.effectiveAvailability(owner) == Availability.available &&
        !entry.bare &&
        entry.reason == null;
    return PopupMenuButton<VoidCallback>(
      key: Key('project-menu-${entry.handle}'),
      tooltip: 'Actions for $label',
      icon: Icon(Icons.more_horiz, size: tokens.spacing.icon),
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        ThemedPopupMenuItem<VoidCallback>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: tokens.typography.strong),
              if (entry.branch != null) Text(entry.path!, style: small),
              Text(
                'Not opened yet. Kumiko stores nothing for it.',
                style: small,
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        if (available)
          ThemedPopupMenuItem<VoidCallback>(
            enabled: !controller.removingProject,
            value: () => controller.openDiscovery(pages, entry),
            child: Row(
              children: [
                Icon(Icons.folder_outlined, size: tokens.spacing.icon),
                SizedBox(width: tokens.spacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Open'),
                      Text(
                        'Uses 1 of the 64 saved folders (${controller.workspaces.length} in use)',
                        style: small,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (available &&
            !entry.unborn &&
            entry.branch != null &&
            pages.mainCheckout?.bare != true)
          _newWorktree(context, owner, entry.branch, fromBranch: true),
        _checkAgain(context, controller, owner),
      ],
    );
  }
}

PopupMenuEntry<VoidCallback> _newWorktree(
  BuildContext context,
  WorkspaceRecord owner,
  String? branch, {
  required bool fromBranch,
}) {
  final space = KumikoTheme.of(context).spacing;
  return ThemedPopupMenuItem<VoidCallback>(
    value: () => showNewWorktree(context, owner, branch),
    child: Row(
      children: [
        Icon(Icons.account_tree_outlined, size: space.icon),
        SizedBox(width: space.sm),
        Flexible(
          child: Text(
            fromBranch && branch != null
                ? 'New worktree from this branch…'
                : 'New worktree…',
          ),
        ),
      ],
    ),
  );
}

PopupMenuEntry<VoidCallback> _checkAgain(
  BuildContext context,
  WorkbenchController controller,
  WorkspaceRecord row,
) {
  final space = KumikoTheme.of(context).spacing;
  return ThemedPopupMenuItem<VoidCallback>(
    enabled:
        controller.effectiveAvailability(row) != Availability.checking &&
        !controller.removingProject,
    value: () => controller.checkAgain(row.id),
    child: Row(
      children: [
        Icon(Icons.refresh, size: space.icon),
        SizedBox(width: space.sm),
        const Flexible(child: Text('Check again')),
      ],
    ),
  );
}

class _ForgetDialog extends StatelessWidget {
  const _ForgetDialog({required this.name, required this.plan});

  final String name;
  final ProjectRemoval plan;

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    final space = tokens.spacing;
    final danger = tokens.status.error;
    return AlertDialog(
      key: const Key('forget-dialog'),
      scrollable: true,
      title: Text('Remove $name from Kumiko?'),
      content: SizedBox(
        width: LayoutGeometry.exitDialogWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kumiko forgets these saved folders and their panel settings:',
            ),
            SizedBox(height: space.sm),
            for (final folder in plan.members)
              Padding(
                key: Key('forget-folder-${folder.id}'),
                padding: EdgeInsets.symmetric(vertical: space.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FolderIcon(folder),
                    SizedBox(width: space.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Flexible(
                                child: Text(
                                  folder.membership?.relativePath ??
                                      folder.label,
                                  style: tokens.typography.mono,
                                ),
                              ),
                              SizedBox(width: space.sm),
                              Flexible(
                                child: Text(
                                  folder.path,
                                  style: tokens.typography.mono.copyWith(
                                    color: tokens.text.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (plan.unreadable.contains(folder.id))
                            Text(
                              'Its unreadable saved copy of the tabs will be deleted.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: danger.foreground),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            SizedBox(height: space.md),
            const Text(
              'Your files, branches and worktrees stay on disk, and chat history is kept. Open the folder again to bring the project back.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          key: const Key('confirm-forget'),
          style: FilledButton.styleFrom(
            backgroundColor: danger.background,
            foregroundColor: danger.foreground,
          ),
          onPressed: () => Navigator.pop(context, true),
          icon: Icon(Icons.close, size: space.icon),
          label: const Text('Remove from Kumiko'),
        ),
      ],
    );
  }
}

class _FolderIcon extends StatelessWidget {
  const _FolderIcon(this.row);

  final WorkspaceRecord row;

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    return Icon(
      row.membership?.kind == ProjectRowKind.worktree
          ? Icons.account_tree_outlined
          : Icons.folder_outlined,
      color: tokens.text.muted,
      size: tokens.spacing.icon,
    );
  }
}
