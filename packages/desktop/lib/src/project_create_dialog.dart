import 'dart:async';

import 'package:flutter/services.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import 'layout_geometry.dart';
import 'theme/kumiko_theme.dart';
import 'workbench_controller.dart';

bool canStartWorktree(WorkbenchController controller, WorkspaceRecord row) {
  final membership = row.membership;
  return controller.effectiveAvailability(row) == Availability.available &&
      membership != null &&
      membership.repository != null &&
      !membership.unborn &&
      (membership.branch != null || membership.commit != null) &&
      controller.projectPages(membership.repository!)?.mainCheckout?.bare !=
          true;
}

void showNewWorktree(
  BuildContext context,
  WorkspaceRecord owner,
  String? branch,
) {
  context.findAncestorStateOfType<WorktreeDialogHostState>()!._open(
    owner,
    branch,
  );
}

class NewWorktreeButton extends StatelessWidget {
  const NewWorktreeButton({
    super.key,
    required this.controller,
    required this.owner,
  });

  final WorkbenchController controller;
  final WorkspaceRecord owner;

  @override
  Widget build(BuildContext context) {
    if (!canStartWorktree(controller, owner)) return const SizedBox.shrink();
    final tokens = KumikoTheme.of(context);
    return Padding(
      padding: EdgeInsets.only(left: tokens.spacing.xxl),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: Key('new-worktree-${owner.id}'),
          icon: Icon(Icons.add, size: tokens.spacing.icon),
          label: const Text('New worktree'),
          onPressed: controller.removingProject
              ? null
              : () => showNewWorktree(context, owner, owner.membership!.branch),
        ),
      ),
    );
  }
}

// A modal Navigator route would continue intercepting the terminal's input
// for the entire Git operation, even with its own fields disabled.
class WorktreeDialogHost extends StatefulWidget {
  const WorktreeDialogHost({
    super.key,
    required this.controller,
    required this.child,
  });

  final WorkbenchController controller;
  final Widget child;

  @override
  State<WorktreeDialogHost> createState() => WorktreeDialogHostState();
}

class WorktreeDialogHostState extends State<WorktreeDialogHost> {
  _CreateDialog? _dialog;
  bool _writing = false;
  bool get modal => _dialog != null && !_writing;

  void _open(WorkspaceRecord owner, String? branch) {
    if (_dialog != null) return;
    setState(() {
      _dialog = _CreateDialog(
        controller: widget.controller,
        owner: owner,
        branch: branch,
        onWriting: (value) => setState(() => _writing = value),
        close: _close,
      );
    });
  }

  void _close() {
    setState(() {
      _dialog = null;
      _writing = false;
    });
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ExcludeFocus(excluding: modal, child: widget.child),
      if (_dialog case final dialog?) ...[
        if (modal)
          ModalBarrier(color: KumikoTheme.of(context).scrim, onDismiss: _close),
        FocusScope(
          key: const Key('worktree-overlay'),
          canRequestFocus: modal,
          child: dialog,
        ),
      ],
    ],
  );
}

class _CreateDialog extends StatefulWidget {
  const _CreateDialog({
    required this.controller,
    required this.owner,
    required this.branch,
    required this.onWriting,
    required this.close,
  });

  final WorkbenchController controller;
  final WorkspaceRecord owner;
  final String? branch;
  final ValueChanged<bool> onWriting;
  final VoidCallback close;

  @override
  State<_CreateDialog> createState() => _CreateDialogState();
}

class _CreateDialogState extends State<_CreateDialog> {
  WorkbenchController get controller => widget.controller;
  late final _repository = widget.owner.membership!.repository!;
  ProjectPages? get _currentPages =>
      controller.projectPages(_repository, kind: ProjectListKind.localBranches);
  late final _pages = _currentPages;
  late int? _generation = widget.owner.generation;
  final _name = TextEditingController();
  Timer? _debounce;
  WorktreePreview? _preview;
  ProjectListEntry? _base;
  bool _loading = true;
  bool _picking = false;
  bool _writing = false;
  ProjectCreateResult? _result;

  bool get _current =>
      _pages != null &&
      _pages == _currentPages &&
      _generation != null &&
      _pages.generation == _generation;

  @override
  void initState() {
    super.initState();
    if (_current) unawaited(_loadBase(widget.branch));
  }

  Future<void> _loadBase(String? branch) async {
    final base = await controller.defaultBase(_repository, branch);
    if (!mounted || !_current) return;
    setState(() {
      _base = base;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
    super.dispose();
  }

  void _edited(String branch) {
    _debounce?.cancel();
    setState(() {
      _preview = null;
      _result = null;
    });
    _debounce = branch.isEmpty
        ? null
        : Timer(const Duration(milliseconds: 200), _validate);
  }

  Future<void> _validate() async {
    if (!_current) return;
    final edit = _debounce;
    final preview = await controller.previewWorktree(_repository, _name.text);
    if (!mounted ||
        !_current ||
        edit != _debounce ||
        preview.branch != _name.text) {
      return;
    }
    setState(() => _preview = preview);
  }

  Future<void> _create() async {
    if (_writing || !_current || _preview == null) return;
    widget.onWriting(true);
    setState(() {
      _writing = true;
      _result = null;
      _picking = false;
    });
    final result = await controller.createWorktree(_preview!, _base!);
    if (!mounted) return;
    if (result.outcome == ProjectCreateOutcome.opened) {
      widget.close();
      return;
    }
    widget.onWriting(false);
    setState(() {
      _writing = false;
      _result = result;
    });
    if (result.gitExitCode != null) {
      // Git failed and may have left files or a ref. The host refreshes the
      // project on exit. Recheck both choices without repeating the write.
      _generation = _pages!.generation;
      _preview = null;
      final branch = _base!.branch;
      _base = null;
      _loading = true;
      if (_current) {
        unawaited(_loadBase(branch));
        unawaited(_validate());
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final tokens = KumikoTheme.of(context);
      final space = tokens.spacing;
      final text = Theme.of(context).textTheme;
      final result = _result;
      final closeOnly =
          result != null &&
          result.outcome != ProjectCreateOutcome.refused &&
          result.gitExitCode == null;
      final stale = !_current;
      final locked = _writing || closeOnly || stale;
      final preview = _preview;
      final blocker = _writing || closeOnly
          ? null
          : stale
          ? 'The project changed. Close this dialog and check again.'
          : controller.creationBlocker(_repository) ?? _pages!.error;
      final ready =
          !locked &&
          blocker == null &&
          _base != null &&
          preview != null &&
          preview.valid &&
          preview.generation == _generation;
      final directoryError = preview?.destinationError;
      final color = directoryError == null
          ? tokens.text.muted
          : tokens.status.error.foreground;
      return CallbackShortcuts(
        bindings: {
          if (!_writing)
            const SingleActivator(LogicalKeyboardKey.escape): () {
              if (_picking) {
                setState(() => _picking = false);
              } else {
                widget.close();
              }
            },
        },
        child: Dialog(
          key: const Key('create-dialog'),
          child: SizedBox(
            width: LayoutGeometry.exitDialogWidth,
            child: Padding(
              padding: EdgeInsets.all(space.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'New worktree in ${widget.owner.label}',
                            style: text.headlineSmall,
                          ),
                          SizedBox(height: space.sm),
                          const Text(
                            'Makes a new branch and checks it out in its own folder next to the others.',
                          ),
                          SizedBox(height: space.lg),
                          TextField(
                            key: const Key('new-branch'),
                            autofocus: true,
                            controller: _name,
                            enabled: !locked,
                            style: tokens.typography.mono,
                            decoration: InputDecoration(
                              labelText: 'New branch',
                              errorText: preview?.branchError,
                              errorMaxLines: 3,
                            ),
                            onChanged: _edited,
                          ),
                          SizedBox(height: space.md),
                          Text('Start from', style: text.labelMedium),
                          OutlinedButton(
                            key: const Key('start-from'),
                            onPressed:
                                locked || _loading || _pages!.error != null
                                ? null
                                : () => setState(() => _picking = !_picking),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _base == null
                                      ? Text(
                                          _loading && !stale
                                              ? 'Checking local branches…'
                                              : 'Choose a local branch',
                                        )
                                      : _Tip(entry: _base!),
                                ),
                                Icon(Icons.expand_more, size: space.icon),
                              ],
                            ),
                          ),
                          if (_picking && !locked)
                            _BasePicker(
                              pages: _pages!,
                              selected: _base,
                              choose: (entry) => setState(() {
                                _base = entry;
                                _picking = false;
                                _result = null;
                              }),
                            ),
                          SizedBox(height: space.md),
                          Text('Folder', style: text.labelMedium),
                          if (preview != null && preview.destination.isNotEmpty)
                            Text(
                              preview.destination,
                              style: tokens.typography.mono.copyWith(
                                color: color,
                              ),
                            ),
                          Text(
                            directoryError ??
                                (_name.text.isNotEmpty &&
                                        preview == null &&
                                        !stale
                                    ? 'Checking the branch and folder…'
                                    : 'Kumiko picks this folder from the branch name.'),
                            style: text.bodySmall?.copyWith(color: color),
                          ),
                          if (blocker != null)
                            Text(
                              blocker,
                              style: text.bodySmall?.copyWith(
                                color: tokens.status.error.foreground,
                              ),
                            ),
                          if (result != null) _Outcome(result),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: space.lg),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: space.sm,
                    children: [
                      if (closeOnly)
                        FilledButton(
                          onPressed: widget.close,
                          child: const Text('Close'),
                        )
                      else ...[
                        TextButton(
                          key: const Key('cancel-creation'),
                          onPressed: _writing ? null : widget.close,
                          child: Text(result == null ? 'Cancel' : 'Close'),
                        ),
                        FilledButton(
                          key: const Key('create-and-open'),
                          onPressed: ready ? _create : null,
                          child: _writing
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox.square(
                                      dimension: space.icon,
                                      child: CircularProgressIndicator(
                                        strokeWidth: space.tight,
                                      ),
                                    ),
                                    SizedBox(width: space.sm),
                                    const Text('Creating…'),
                                  ],
                                )
                              : const Text('Create and open'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _Outcome extends StatelessWidget {
  const _Outcome(this.result);
  final ProjectCreateResult result;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final failure =
        result.outcome == ProjectCreateOutcome.refused ||
        result.gitExitCode != null;
    final status = failure ? theme.status.error : theme.status.warning;
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: EdgeInsets.only(top: theme.spacing.md),
        padding: EdgeInsets.all(theme.spacing.md),
        color: status.background,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              switch (result.outcome) {
                ProjectCreateOutcome.refused => "Couldn't create the worktree.",
                ProjectCreateOutcome.createdNotOpened =>
                  'The worktree was created but not opened.',
                ProjectCreateOutcome.unknown =>
                  result.gitExitCode == null
                      ? "Kumiko couldn't confirm the new worktree."
                      : "Git couldn't create the worktree.",
                ProjectCreateOutcome.opened => throw StateError(
                  'Already opened',
                ),
              },
              style: theme.typography.strong.copyWith(color: status.foreground),
            ),
            Text(result.path, style: theme.typography.mono),
            Text(result.reason!, style: theme.typography.mono),
            Text(
              failure ? 'Nothing was opened, and Kumiko deleted nothing.' : 'Check the project again. If Git lists the worktree, open it from there to verify it.',
            ),
          ],
        ),
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.entry, this.selected = false});
  final ProjectListEntry entry;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final commit = entry.commit!;
    return Row(
      children: [
        Icon(
          selected ? Icons.check : Icons.account_tree_outlined,
          size: theme.spacing.icon,
        ),
        SizedBox(width: theme.spacing.sm),
        Expanded(
          child: Tooltip(
            message: entry.branch!,
            child: Text(
              entry.branch!,
              overflow: TextOverflow.ellipsis,
              style: theme.typography.mono,
            ),
          ),
        ),
        SizedBox(width: theme.spacing.sm),
        Tooltip(
          message: commit,
          child: Text(
            commit.length > 7 ? commit.substring(0, 7) : commit,
            style: theme.typography.mono.copyWith(color: theme.text.muted),
          ),
        ),
      ],
    );
  }
}

class _BasePicker extends StatefulWidget {
  const _BasePicker({
    required this.pages,
    required this.selected,
    required this.choose,
  });
  final ProjectPages pages;
  final ProjectListEntry? selected;
  final ValueChanged<ProjectListEntry> choose;

  @override
  State<_BasePicker> createState() => _BasePickerState();
}

class _BasePickerState extends State<_BasePicker> {
  final _shown = <ProjectListEntry>[];
  int _first = 0;
  int _next = 0;
  String _filter = '';
  int _request = 0;
  bool _backwards = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    unawaited(_page(0));
  }

  // Search across page boundaries but keep only one page of matches. A
  // sparse filter must not make scrolling reload evicted pages in a loop.
  Future<void> _page(int index, {bool backwards = false}) async {
    final request = ++_request;
    final pages = widget.pages;
    final generation = pages.generation;
    setState(() {
      _loading = true;
      _shown.clear();
    });
    final start = index;
    while (index >= 0 && index < pages.itemCount && pages.error == null) {
      var entry = pages.entryAt(index);
      if (entry == null) {
        if (_shown.isNotEmpty) break;
        await pages.load(index);
        if (!mounted || request != _request || generation != pages.generation) {
          return;
        }
        entry = pages.entryAt(index);
        if (entry == null) break;
      }
      if (_filter.isEmpty || entry.branch!.toLowerCase().contains(_filter)) {
        _shown.add(entry);
      }
      index += backwards ? -1 : 1;
      if (_shown.length == maxProjectPageEntries) break;
    }
    setState(() {
      _first = backwards ? index + 1 : start;
      _next = backwards ? start + 1 : index;
      _backwards = backwards;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KumikoTheme.of(context);
    final canGoBack = _first > 0;
    final canGoForward = _next < widget.pages.itemCount;
    return Column(
      key: const Key('base-picker'),
      children: [
        TextField(
          key: const Key('filter-branches'),
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Filter local branches',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) {
            _filter = value.toLowerCase();
            unawaited(_page(0));
          },
        ),
        if (_loading)
          const LinearProgressIndicator()
        else if (_shown.isEmpty)
          const Text('No matching local branches.')
        else
          SizedBox(
            height: LayoutGeometry.worktreePickerHeight,
            child: ListView.builder(
              key: ValueKey(_request),
              primary: false,
              itemCount: _shown.length,
              itemBuilder: (context, index) {
                final entry =
                    _shown[_backwards ? _shown.length - 1 - index : index];
                return TextButton(
                  onPressed: () => widget.choose(entry),
                  child: _Tip(
                    entry: entry,
                    selected: widget.selected?.handle == entry.handle,
                  ),
                );
              },
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                'Local branches only. Fetch in a terminal to start from a remote branch.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: tokens.text.muted),
              ),
            ),
            if (!_loading && canGoBack)
              IconButton(
                tooltip: 'Previous branches',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _page(_first - 1, backwards: true),
              ),
            if (!_loading && canGoForward)
              IconButton(
                tooltip: 'More branches',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _page(_next),
              ),
          ],
        ),
      ],
    );
  }
}
