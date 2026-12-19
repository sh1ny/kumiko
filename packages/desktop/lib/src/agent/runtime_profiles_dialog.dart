import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:host_protocol/host_protocol.dart';

import '../layout_geometry.dart';
import 'agent_controller.dart' show RuntimeSelection;
import '../theme/focus_outline.dart';
import '../theme/kumiko_theme.dart';
import '../workbench_controller.dart';
import '../workbench_page.dart' show workbenchContextOf;

String runtimeProfileExample(TargetPlatform platform) =>
    platform == TargetPlatform.windows
    ? r'node.exe <nodejs dir>\node_modules\npm\bin\npx-cli.js -y @agentclientprotocol/claude-agent-acp@<version>'
    : 'npx -y @agentclientprotocol/claude-agent-acp@<version>';
const runtimeInstallMessage =
    'Install Node ≥ 22 and @agentclientprotocol/claude-agent-acp, or add an argv runtime profile for your installed adapter.';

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
                Navigator.of(context).pop((profile: null, makeDefault: false)),
            child: const Text('Add profile'),
          ),
      ],
    );
  }
}

String _installRuntime(String kind) => switch (kind) {
  'codex' => 'Install Codex CLI or add an argv profile for your installed Codex executable.',
  'omp' => 'Install the native OMP executable or add an argv profile for your installed OMP executable.',
  _ => runtimeInstallMessage,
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
        '${_installRuntime(runtimeKind)}${message == null ? '' : '\n$message'}',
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
  return showRuntimeProfilesDialog(
    context,
    controller,
    startWithNew: true,
    initialKind: runtimeKind,
    returnSaved: true,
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
    final added = await showRuntimeProfilesDialog(
      context,
      controller,
      startWithNew: true,
      initialKind: kind!,
      returnSaved: true,
    );
    return added == null || generation != controller.runtimeHostGeneration
        ? null
        : (profile: added, checked: false);
  }
  if (!choice.makeDefault) return (profile: profile, checked: false);
  try {
    await controller.setDefaultRuntimeProfile(profile.id, profile.runtimeKind);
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
    profileId: selected.profile.id,
    checkedProfile: selected.checked ? selected.profile : null,
  );
}

Future<void> launchAgentFlow(
  BuildContext context,
  WorkbenchController controller, {
  bool choose = false,
  String? profileId,
  String? workspaceId,
  String runtimeKind = 'claude-code',
  RuntimeProfile? checkedProfile,
}) async {
  context = workbenchContextOf(context);
  final generation = controller.runtimeHostGeneration;
  final result = await controller.launchAgent(
    choose: choose,
    profileId: profileId,
    workspaceId: workspaceId,
    runtimeKind: runtimeKind,
    checkedProfile: checkedProfile,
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
        profileId: picked.profile.id,
        workspaceId: result.workspaceId,
        runtimeKind: runtimeKind,
        checkedProfile: picked.checked ? picked.profile : null,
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
        profileId: added.id,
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

Future<RuntimeProfile?> showRuntimeProfilesDialog(
  BuildContext context,
  WorkbenchController controller, {
  bool startWithNew = false,
  String initialKind = 'claude-code',
  bool returnSaved = false,
  bool makeDefault = false,
  RuntimeProfile? editProfile,
}) => showDialog<RuntimeProfile>(
  context: context,
  builder: (_) => RuntimeProfilesDialog(
    controller: controller,
    startWithNew: startWithNew,
    initialKind: initialKind,
    returnSaved: returnSaved,
    makeDefault: makeDefault,
    editProfile: editProfile,
    onStartProfile: (profile, workspace) => launchAgentFlow(
      context,
      controller,
      workspaceId: workspace,
      profileId: profile.id,
      runtimeKind: profile.runtimeKind,
    ),
  ),
);

class RuntimeProfilesDialog extends StatefulWidget {
  const RuntimeProfilesDialog({
    super.key,
    required this.controller,
    this.startWithNew = false,
    this.initialKind = 'claude-code',
    this.returnSaved = false,
    this.makeDefault = false,
    this.editProfile,
    this.onStartProfile,
  });

  final WorkbenchController controller;
  final bool startWithNew;
  final String initialKind;
  final bool returnSaved;
  final bool makeDefault;
  final RuntimeProfile? editProfile;
  final void Function(RuntimeProfile, String)? onStartProfile;

  @override
  State<RuntimeProfilesDialog> createState() => _RuntimeProfilesDialogState();
}

class RuntimeProfilesSection extends StatelessWidget {
  const RuntimeProfilesSection({
    super.key,
    required this.controller,
    required this.busy,
    required this.onAdd,
    required this.onEdit,
    required this.onCopy,
    required this.onRemove,
    required this.onSetDefault,
    required this.onStart,
  });

  final WorkbenchController controller;
  final bool busy;
  final ValueChanged<String> onAdd;
  final ValueChanged<RuntimeProfile> onEdit;
  final ValueChanged<RuntimeProfile> onCopy;
  final ValueChanged<RuntimeProfile> onRemove;
  final ValueChanged<RuntimeProfile> onSetDefault;
  final ValueChanged<RuntimeProfile> onStart;

  @override
  Widget build(BuildContext context) {
    final list = controller.runtimes;
    if (list == null) return const Text('Runtime profiles are unavailable.');
    final groups = {
      for (final kind in supportedRuntimeKinds) kind: <RuntimeProfile>[],
    };
    for (final profile in list.profiles) {
      (groups[profile.runtimeKind] ??= []).add(profile);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: kind, value: profiles) in groups.entries)
          _group(context, list, kind, profiles),
      ],
    );
  }

  Widget _group(
    BuildContext context,
    RuntimeListResult list,
    String kind,
    List<RuntimeProfile> profiles,
  ) {
    final supported = supportedRuntimeKinds.contains(kind);
    final label = supported ? WorkbenchController.runtimeLabel(kind) : kind;
    final entry = supported ? list.defaultFor(kind) : null;
    final name = entry?.profileName ?? entry?.profileId;
    final startUnavailable = controller.selectedWorkspace == null
        ? 'Select a project folder to start a chat.'
        : controller.runtimeUnavailableReason(kind);
    return Column(
      key: Key('runtime-group-$kind'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        if (!supported)
          Text('This version cannot run $kind.')
        else if (name != null && entry?.available == false)
          Text('Default missing: $name'),
        if (supported && profiles.isEmpty) ...[
          Text(_installRuntime(kind)),
          TextButton(
            key: Key('add-runtime-$kind'),
            onPressed: busy ? null : () => onAdd(kind),
            child: Text('Add $label profile'),
          ),
        ],
        for (final profile in profiles)
          ListTile(
            title: Text(
              '${profile.name}${entry?.profileId == profile.id ? ' (default)' : ''}',
            ),
            subtitle: Text(profile.executable),
            trailing: Wrap(
              children: [
                if (supported) ...[
                  Tooltip(
                    message: startUnavailable ?? 'Start with ${profile.name}',
                    child: TextButton(
                      key: Key('runtime-start-${profile.id}'),
                      onPressed: busy || startUnavailable != null
                          ? null
                          : () => onStart(profile),
                      child: const Text('Start'),
                    ),
                  ),
                  if (entry?.profileId != profile.id)
                    TextButton(
                      key: Key('runtime-set-default-${profile.id}'),
                      onPressed: busy ? null : () => onSetDefault(profile),
                      child: const Text('Set default'),
                    ),
                ],
                if (profile.isBuiltin || !supported)
                  TextButton(
                    key: Key('runtime-copy-${profile.id}'),
                    onPressed: busy ? null : () => onCopy(profile),
                    child: const Text('Copy as new profile'),
                  )
                else
                  TextButton(
                    key: Key('runtime-edit-${profile.id}'),
                    onPressed: busy ? null : () => onEdit(profile),
                    child: const Text('Edit'),
                  ),
                if (!profile.isBuiltin)
                  TextButton(
                    key: Key('runtime-remove-${profile.id}'),
                    onPressed: busy ? null : () => onRemove(profile),
                    child: const Text('Remove'),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RuntimeProfilesDialogState extends State<RuntimeProfilesDialog> {
  final _name = TextEditingController();
  final _executable = TextEditingController();
  final _args = TextEditingController();
  final _env = TextEditingController();
  String? _editing;
  bool _lockKind = false;
  bool _makeDefault = false;
  late final int _generation;
  String _runtimeKind = 'claude-code';
  bool get _supportedKind => supportedRuntimeKinds.contains(_runtimeKind);
  List<String>? _keptArgs;
  Map<String, String>? _keptEnv;
  List<String> _issues = const [];
  String? _error;
  bool _busy = false;
  WorkbenchController get controller => widget.controller;
  @override
  void initState() {
    super.initState();
    _generation = controller.runtimeHostGeneration;
    _makeDefault = widget.makeDefault;
    if (widget.editProfile case final profile?) {
      _edit(profile);
    } else if (widget.startWithNew) {
      _edit(null, kind: widget.initialKind);
    }
    controller.refreshRuntimes();
  }

  @override
  void dispose() {
    for (final field in [_name, _executable, _args, _env]) {
      field.dispose();
    }
    super.dispose();
  }

  bool _breaksLine(String value) =>
      value.contains('\n') || value.contains('\r');
  void _edit(RuntimeProfile? profile, {bool copy = false, String? kind}) {
    _lockKind = (profile != null && !copy) || widget.returnSaved;
    _editing = profile == null || copy ? controller.newProfileId() : profile.id;
    _name.text = profile == null
        ? ''
        : copy
        ? '${profile.name} copy'
        : profile.name;
    _runtimeKind =
        kind ??
        (supportedRuntimeKinds.contains(profile?.runtimeKind)
            ? profile!.runtimeKind
            : widget.initialKind);
    _executable.text = profile?.executable ?? '';
    final args = profile?.args ?? const <String>[];
    final env = profile?.env ?? const <String, String>{};
    _keptArgs = args.any((a) => a.isEmpty || _breaksLine(a)) ? args : null;
    _keptEnv =
        env.entries.any((e) => _breaksLine(e.key) || _breaksLine(e.value))
        ? env
        : null;
    _args.text = args.join('\n');
    _env.text = env.entries.map((e) => '${e.key}=${e.value}').join('\n');
    _error = null;
    _issues = const [];
  }

  Future<void> _run(Future<void> Function() operation) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await operation();
    } on RpcException catch (e) {
      if (mounted) setState(() => _error = '${e.reason}: ${e.message}');
    } on ConnectionClosedException {
      if (mounted) setState(() => _error = 'The host is gone.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final issues = <String>[];
    final env = <String, String>{...?_keptEnv};
    if (_keptEnv == null) {
      for (final line in _env.text.split('\n')) {
        if (line.trim().isEmpty) continue;
        final separator = line.indexOf('=');
        if (separator < 0) {
          issues.add('The environment line "$line" is not NAME=value.');
        } else {
          env[line.substring(0, separator)] = line.substring(separator + 1);
        }
      }
    }
    final definition = RuntimeProfileDefinition(
      id: _editing!,
      name: _name.text.trim(),
      runtimeKind: _runtimeKind,
      executable: _executable.text.trim(),
      args:
          _keptArgs ??
          [
            for (final line in _args.text.split('\n'))
              if (line.isNotEmpty) line,
          ],
      env: env,
    );
    issues.addAll(definition.validate().map((issue) => issue.message));
    if (issues.isNotEmpty) {
      setState(() => _issues = issues);
      return;
    }
    await _run(() async {
      if (_generation != controller.runtimeHostGeneration) {
        throw RpcException(
          ErrorCode.storeError,
          'The host changed. Reopen this editor.',
        );
      }
      final saved = await controller.saveRuntimeProfile(
        RuntimeProfile.fromJson(definition.toJson()),
      );
      if (_generation != controller.runtimeHostGeneration || !mounted) return;
      if (_makeDefault) {
        await controller.setDefaultRuntimeProfile(saved.id, saved.runtimeKind);
      }
      if (!mounted) return;
      if (widget.returnSaved) {
        Navigator.of(context).pop(saved);
      } else {
        setState(() {
          _editing = null;
          _issues = const [];
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) => Dialog(
    key: const Key('runtime-profiles-dialog'),
    child: SizedBox(
      width: LayoutGeometry.runtimeProfilesWidth,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => SingleChildScrollView(
          padding: EdgeInsets.all(KumikoTheme.of(context).spacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _editing == null ? 'Runtime profiles' : 'Runtime profile',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_editing == null) ...[
                RuntimeProfilesSection(
                  controller: controller,
                  busy: _busy,
                  onAdd: (kind) => setState(() => _edit(null, kind: kind)),
                  onEdit: (profile) => setState(() => _edit(profile)),
                  onCopy: (profile) =>
                      setState(() => _edit(profile, copy: true)),
                  onRemove: (profile) =>
                      _run(() => controller.removeRuntimeProfile(profile.id)),
                  onSetDefault: (profile) => _run(
                    () => controller.setDefaultRuntimeProfile(
                      profile.id,
                      profile.runtimeKind,
                    ),
                  ),
                  onStart: (profile) {
                    final target = controller.selectedWorkspace;
                    if (target == null) return;
                    Navigator.of(context).pop();
                    widget.onStartProfile?.call(profile, target);
                  },
                ),
                Row(
                  children: [
                    OutlinedButton(
                      key: const Key('add-runtime-profile'),
                      onPressed: _busy
                          ? null
                          : () => setState(() => _edit(null)),
                      child: const Text('Add profile'),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ] else ...[
                DropdownButtonFormField<String>(
                  key: const Key('runtime-kind'),
                  isExpanded: true,
                  initialValue: _runtimeKind,
                  decoration: const InputDecoration(labelText: 'Runtime kind'),
                  items: [
                    if (!_supportedKind)
                      DropdownMenuItem(
                        value: _runtimeKind,
                        child: Text('Unsupported runtime kind: $_runtimeKind'),
                      ),
                    const DropdownMenuItem(
                      value: 'claude-code',
                      child: Text('Claude Code · ACP adapter'),
                    ),
                    const DropdownMenuItem(
                      value: 'codex',
                      child: Text('Codex native App Server'),
                    ),
                    const DropdownMenuItem(
                      value: 'omp',
                      child: Text('OMP native RPC'),
                    ),
                  ],
                  onChanged: _busy || _lockKind || !_supportedKind
                      ? null
                      : (value) => setState(() => _runtimeKind = value!),
                ),
                SelectableText(
                  !_supportedKind
                      ? 'This runtime kind is not supported by this desktop. The stored profile is preserved read-only.'
                      : switch (_runtimeKind) {
                          'codex' => 'Codex 0.166.0 or newer. Use an absolute native executable and app-server as an argument. Sign in through Codex in a terminal.',
                          'omp' => 'OMP 18.20.1 or newer. Use an absolute native executable with --mode and rpc as separate arguments. Run omp in a terminal to set up sign-in and models.',
                          _ =>
                            'Example: ${runtimeProfileExample(defaultTargetPlatform)}',
                        },
                ),
                if (widget.makeDefault)
                  CheckboxListTile(
                    key: const Key('make-runtime-default'),
                    value: _makeDefault,
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _makeDefault = value!),
                    title: Text(
                      'Make it the default for ${WorkbenchController.runtimeLabel(_runtimeKind)}',
                    ),
                  ),
                _field('name', 'Name', _name),
                _field('executable', 'Executable', _executable),
                _field(
                  'args',
                  'Arguments, one per line',
                  _args,
                  multiline: true,
                  kept: _keptArgs != null,
                ),
                _field(
                  'env',
                  'Environment, NAME=value per line',
                  _env,
                  multiline: true,
                  kept: _keptEnv != null,
                ),
                for (final issue in _issues)
                  Text(
                    issue,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (_lockKind && !widget.returnSaved)
                      TextButton(
                        key: const Key('runtime-copy-editing'),
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _editing = controller.newProfileId();
                                _name.text = '${_name.text} copy';
                                _lockKind = false;
                              }),
                        child: const Text('Copy as new profile'),
                      ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : widget.returnSaved
                          ? () => Navigator.of(context).pop()
                          : () => setState(() => _editing = null),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      key: const Key('runtime-profile-save'),
                      onPressed: _busy || !_supportedKind ? null : _save,
                      child: const Text('Save'),
                    ),
                  ],
                ),
              ],
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
    ),
  );
  Widget _field(
    String id,
    String label,
    TextEditingController value, {
    bool multiline = false,
    bool kept = false,
  }) => Padding(
    padding: EdgeInsets.only(top: KumikoTheme.of(context).spacing.sm),
    child: TextField(
      key: Key('runtime-profile-$id'),
      controller: value,
      enabled: _supportedKind,
      minLines: multiline ? 2 : 1,
      maxLines: multiline ? null : 1,
      readOnly: kept || _busy,
      decoration: InputDecoration(
        labelText: label,
        helperText: kept
            ? 'Holds an empty entry or a line break; kept unchanged.'
            : null,
      ),
    ),
  );
}
