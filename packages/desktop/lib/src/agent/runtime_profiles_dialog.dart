import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:host_protocol/host_protocol.dart';

import '../layout_geometry.dart';
import 'agent_controller.dart' show RuntimeSelection;
import '../theme/focus_outline.dart';
import '../workbench_controller.dart';
import '../workbench_page.dart' show openAgentSettings, workbenchContextOf;

typedef _RuntimeChoice = ({RuntimeProfile? profile, bool makeDefault});

Future<_RuntimeChoice?> _showRuntimePicker(
  BuildContext context,
  AgentLaunch launch, {
  String? kind,
}) => showDialog<_RuntimeChoice>(
  context: context,
  builder: (_) => _RuntimePicker(launch: launch, kind: kind),
);

class _RuntimePicker extends StatefulWidget {
  const _RuntimePicker({required this.launch, required this.kind});

  final AgentLaunch launch;
  final String? kind;

  @override
  State<_RuntimePicker> createState() => _RuntimePickerState();
}

class _RuntimePickerState extends State<_RuntimePicker> {
  late final _rows = [
    for (final kind in supportedRuntimeKinds)
      for (final profile in widget.launch.profiles)
        if (profile.runtimeKind == kind) profile,
  ];
  late final _nodes = [
    for (final profile in _rows) FocusNode(debugLabel: profile.id),
  ];
  late bool _makeDefault = widget.launch.missingDefault;

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _pick(RuntimeProfile profile) =>
      Navigator.of(context).pop((profile: profile, makeDefault: _makeDefault));

  KeyEventResult _rowKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final index = _nodes.indexWhere((node) => node.hasFocus);
    if (index < 0) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowUp:
        final step = event.logicalKey == LogicalKeyboardKey.arrowDown ? 1 : -1;
        final next = _nodes[(index + step) % _nodes.length];
        next.requestFocus();
        if (next.context case final rowContext?) {
          Scrollable.ensureVisible(
            rowContext,
            alignmentPolicy: step > 0
                ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
                : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
          );
        }
      case LogicalKeyboardKey.space:
        setState(() => _makeDefault = !_makeDefault);
      case LogicalKeyboardKey.enter:
        _pick(_rows[index]);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final launch = widget.launch;
    final kind = widget.kind;
    return AlertDialog(
      key: const Key('runtime-profile-picker'),
      title: const Text('Choose a runtime profile'),
      content: SizedBox(
        width: LayoutGeometry.runtimePickerWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (launch.message case final message?) Text(message),
            Flexible(
              child: Focus(
                canRequestFocus: false,
                onKeyEvent: _rowKey,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (index, profile) in _rows.indexed) ...[
                        if (index == 0 ||
                            _rows[index - 1].runtimeKind != profile.runtimeKind)
                          Text(
                            WorkbenchController.runtimeLabel(
                              profile.runtimeKind,
                            ),
                          ),
                        FocusEdge(
                          node: _nodes[index],
                          child: ListTile(
                            key: Key('pick-runtime-${profile.id}'),
                            focusNode: _nodes[index],
                            autofocus: index == 0,
                            title: Text(
                              '${profile.name}${launch.runtimeList?.defaultFor(profile.runtimeKind)?.profileId == profile.id ? ' (default)' : ''}',
                            ),
                            subtitle: Text(profile.executable),
                            onTap: () => _pick(profile),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            CheckboxListTile(
              key: const Key('make-runtime-default'),
              controlAffinity: ListTileControlAffinity.leading,
              value: _makeDefault,
              onChanged: (value) => setState(() => _makeDefault = value!),
              title: Text(
                kind == null
                    ? 'Make it the default'
                    : 'Make it the default for ${WorkbenchController.runtimeLabel(kind)}',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        if (kind != null)
          TextButton(
            onPressed: () =>
                Navigator.of(context)
                    .pop((profile: null, makeDefault: _makeDefault)),
            child: const Text('Add profile'),
          ),
      ],
    );
  }
}

String runtimeInstallGuidance(String kind) => switch (kind) {
  'codex' => 'Install Codex CLI or add an argv profile for your installed Codex executable.',
  'omp' => 'Install the native OMP executable (19.8.4 or newer) or add an argv profile for your installed OMP executable.',
  _ => 'Install Node ≥ 22 and @agentclientprotocol/claude-agent-acp, or add an argv runtime profile for your installed adapter.',
};

Future<RuntimeProfile?> _configureMissingRuntime(
  BuildContext context,
  WorkbenchController controller,
  String? message, {
  required String runtimeKind,
  required bool missingDefault,
}) async {
  final label = WorkbenchController.runtimeLabel(runtimeKind);
  final add = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const Key('no-runtime-profile-prompt'),
      title: const Text('No runtime profile'),
      content: Text(
        '${runtimeInstallGuidance(runtimeKind)}${message == null ? '' : '\n$message'}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text('Add $label profile'),
        ),
      ],
    ),
  );
  if (add != true || !context.mounted) return null;
  return openAgentSettings(
    context,
    newKind: runtimeKind,
    makeDefault: missingDefault,
  );
}

Future<RuntimeSelection?> _selectRuntime(
  BuildContext context,
  WorkbenchController controller,
  AgentLaunch launch, {
  String? kind,
}) async {
  final generation = controller.runtimeHostGeneration;
  final choice = await _showRuntimePicker(context, launch, kind: kind);
  if (!context.mounted ||
      choice == null ||
      generation != controller.runtimeHostGeneration) {
    return null;
  }
  final profile = choice.profile;
  if (profile == null) {
    final added = await openAgentSettings(
      context,
      newKind: kind!,
      makeDefault: choice.makeDefault,
    );
    return added == null || generation != controller.runtimeHostGeneration
        ? null
        : (profile: added, checked: false);
  }
  if (!choice.makeDefault) return (profile: profile, checked: false);
  try {
    final snapshot = await controller.setDefaultRuntimeProfile(
      profile.id,
      profile.runtimeKind,
    );
    if (!snapshot.profiles.any(
      (entry) =>
          entry.id == profile.id && entry.runtimeKind == profile.runtimeKind,
    )) {
      throw RpcException(ErrorCode.invalidProfile);
    }
  } on ConnectionClosedException {
    if (context.mounted) {
      _runtimeNotice(context, 'Host lost. No session was started.');
    }
    return null;
  } on RpcException catch (error) {
    if (error.reason == ErrorCode.invalidProfile) {
      if (context.mounted) {
        _runtimeNotice(
          context,
          '${profile.name} is no longer a ${WorkbenchController.runtimeLabel(profile.runtimeKind)} profile.',
        );
      }
      await controller.refreshRuntimes();
      return null;
    }
    if (context.mounted) {
      _runtimeNotice(
        context,
        'Could not set the runtime default: ${error.message.isEmpty ? error.reason : error.message}',
      );
    }
  }
  if (generation != controller.runtimeHostGeneration) return null;
  return (profile: profile, checked: true);
}

void _runtimeNotice(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

/// Recovery stays in the original pane and never opens a new tab.
Future<RuntimeSelection?> chooseRecoveryRuntime(
  BuildContext context,
  WorkbenchController controller,
  RuntimeListResult list, {
  String runtimeKind = 'claude-code',
}) async {
  if (!context.mounted) return null;
  final entry = list.defaultFor(runtimeKind);
  final missing = entry?.available == false && entry?.profileId != null;
  final message = missing
      ? 'The default profile ${entry?.profileName ?? entry?.profileId} is missing.'
      : entry?.reason;
  if (list.profiles.isEmpty) {
    final profile = await _configureMissingRuntime(
      context,
      controller,
      message,
      runtimeKind: runtimeKind,
      missingDefault: missing,
    );
    return profile == null ? null : (profile: profile, checked: false);
  }
  return _selectRuntime(
    context,
    controller,
    AgentLaunch(
      AgentLaunchKind.chooseProfile,
      profiles: list.profiles,
      runtimeList: list,
      missingDefault: missing,
      message: message,
    ),
    kind: runtimeKind,
  );
}

Future<void> launchAnyRuntimeProfile(
  BuildContext context,
  WorkbenchController controller,
) async {
  context = workbenchContextOf(context);
  final workspace = controller.selectedWorkspace;
  if (workspace == null) return;
  final generation = controller.runtimeHostGeneration;
  final list = await controller.refreshRuntimes();
  if (!context.mounted ||
      list == null ||
      generation != controller.runtimeHostGeneration) {
    return;
  }
  final selected = await _selectRuntime(
    context,
    controller,
    AgentLaunch(
      AgentLaunchKind.chooseProfile,
      profiles: list.profiles,
      runtimeList: list,
    ),
  );
  if (!context.mounted || selected == null) return;
  await launchAgentFlow(
    context,
    controller,
    workspaceId: workspace,
    runtimeKind: selected.profile.runtimeKind,
    selection: selected,
  );
}

Future<void> launchAgentFlow(
  BuildContext context,
  WorkbenchController controller, {
  String? workspaceId,
  String runtimeKind = 'claude-code',
  RuntimeSelection? selection,
}) async {
  context = workbenchContextOf(context);
  final generation = controller.runtimeHostGeneration;
  final result = await controller.launchAgent(
    workspaceId: workspaceId,
    runtimeKind: runtimeKind,
    selection: selection,
  );
  if (!context.mounted || generation != controller.runtimeHostGeneration) {
    return;
  }
  switch (result.kind) {
    case AgentLaunchKind.opened:
      return;
    case AgentLaunchKind.chooseProfile:
      final picked = await _selectRuntime(
        context,
        controller,
        result,
        kind: runtimeKind,
      );
      if (!context.mounted || picked == null) return;
      await launchAgentFlow(
        context,
        controller,
        workspaceId: result.workspaceId,
        runtimeKind: runtimeKind,
        selection: picked,
      );
    case AgentLaunchKind.noProfile:
      final added = await _configureMissingRuntime(
        context,
        controller,
        result.message,
        runtimeKind: runtimeKind,
        missingDefault: result.missingDefault,
      );
      if (!context.mounted ||
          added == null ||
          generation != controller.runtimeHostGeneration) {
        return;
      }
      await launchAgentFlow(
        context,
        controller,
        selection: (profile: added, checked: false),
        workspaceId: result.workspaceId,
        runtimeKind: runtimeKind,
      );
    case AgentLaunchKind.noWorkspace:
      final open = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            '${switch (runtimeKind) {
              'codex' => 'Codex',
              'omp' => 'OMP',
              _ => 'Claude Code',
            }} needs a workspace',
          ),
          content: const Text(
            'Open or select a folder first. No agent has been started.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Open folder'),
            ),
          ],
        ),
      );
      if (open == true) await controller.openFolder();
    case AgentLaunchKind.unavailable || AgentLaunchKind.failed:
      if (result.message != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(result.message!)));
      }
  }
}
