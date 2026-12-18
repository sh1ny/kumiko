import 'package:material_ui/material_ui.dart';

import 'exit_coordinator.dart';
import 'layout_geometry.dart';
import 'theme/kumiko_theme.dart';

/// The exit dialog (app-exit): every affected item with its own **Stop**,
/// **Stop processes and close** with its consequences, and **Cancel**. It
/// follows the coordinator's live list.
class ExitDialog extends StatelessWidget {
  const ExitDialog({super.key, required this.coordinator});

  final ExitCoordinator coordinator;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: coordinator,
      builder: (context, _) {
        if (coordinator.phase == ExitPhase.quitting) {
          return const AlertDialog(
            key: Key('exit-dialog'),
            title: Text('Quitting…'),
            content: Text(
              'Saving the workbench and ending the host.',
              key: Key('exit-quitting'),
            ),
          );
        }
        final items = coordinator.items;
        final space = KumikoTheme.of(context).spacing;
        return AlertDialog(
          key: const Key('exit-dialog'),
          title: const Text('Quit Kumiko?'),
          content: SizedBox(
            width: LayoutGeometry.exitDialogWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (coordinator.hostLost)
                  Padding(
                    padding: EdgeInsets.only(bottom: space.sm),
                    child: const Text(
                      'The host was lost; the processes it ran have ended.',
                      key: Key('exit-host-lost'),
                    ),
                  ),
                Text(
                  items.isEmpty
                      ? 'Nothing is left to stop.'
                      : 'These items are still running or unsaved:',
                ),
                SizedBox(height: space.sm),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final item in items)
                          _ItemRow(coordinator: coordinator, item: item),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: space.md),
                Text(
                  coordinator.consequences,
                  key: const Key('exit-consequences'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const Key('exit-cancel'),
              focusNode: coordinator.dialogFocus,
              autofocus: true,
              onPressed: coordinator.cancel,
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('exit-stop-all'),
              onPressed: coordinator.stopAllAndClose,
              child: const Text('Stop processes and close'),
            ),
          ],
        );
      },
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.coordinator, required this.item});

  final ExitCoordinator coordinator;
  final ExitItem item;

  @override
  Widget build(BuildContext context) {
    final failure = item.failure;
    final tokens = KumikoTheme.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: tokens.spacing.xs),
      child: Row(
        key: Key('exit-item-${item.paneId}'),
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: tokens.typography.strong),
                if (item.folder.isNotEmpty)
                  Text(
                    'In ${item.folder}',
                    key: Key('exit-folder-${item.paneId}'),
                  ),
                if (item.work case final work?)
                  Text('${item.kindLabel}: $work'),
                if (failure != null)
                  Text(
                    '${item.kindLabel}: $failure — cleanup unresolved',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (item.draft case final draft?) Text(draft),
              ],
            ),
          ),
          if (item.canStop)
            TextButton(
              key: Key('exit-stop-${item.paneId}'),
              onPressed: () => coordinator.stop(item.paneId),
              child: const Text('Stop'),
            ),
        ],
      ),
    );
  }
}
