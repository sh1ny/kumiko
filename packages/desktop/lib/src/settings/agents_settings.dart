import 'dart:async';

import 'package:domain/domain.dart'
    show
        RuntimeProfileDefinition,
        ManagedArgumentMatch,
        matchManagedArguments,
        runtimePermissionLevel,
        maxProfileNameBytes;
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../agent/runtime_profiles_dialog.dart' show runtimeInstallGuidance;
import '../layout_geometry.dart';
import '../theme/kumiko_theme.dart';
import '../theme/windows_caption.dart';
import '../workbench_controller.dart';

ButtonStyle _settingsActionStyle(KumikoTheme theme) => TextButton.styleFrom(
  minimumSize: settingsInlineButtonMinimumSize,
  visualDensity: VisualDensity.standard,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  padding: const EdgeInsets.symmetric(horizontal: settingsInlineButtonInset),
  textStyle: settingsOverviewText(theme),
);

enum _RowAction { start, setDefault, edit, copy, reset, remove }

const _labels = {
  _RowAction.start: 'Start',
  _RowAction.setDefault: 'Set default',
  _RowAction.edit: 'Edit',
  _RowAction.copy: 'Copy as new profile',
  _RowAction.reset: 'Reset',
  _RowAction.remove: 'Remove',
};

const _keys = {
  _RowAction.start: 'start',
  _RowAction.setDefault: 'set-default',
  _RowAction.edit: 'edit',
  _RowAction.copy: 'copy',
  _RowAction.reset: 'reset',
  _RowAction.remove: 'remove',
};

Key _actionKey(_RowAction action, String id) =>
    Key('runtime-${_keys[action]}-$id');

class AgentsSettings extends StatefulWidget {
  const AgentsSettings({
    super.key,
    required this.controller,
    required this.narrow,
    this.profileId,
    this.newKind,
    this.makeDefault = false,
    required this.onPicked,
    required this.onStart,
    required this.frame,
  });

  final WorkbenchController controller;
  final bool narrow;
  final String? profileId;
  final String? newKind;
  final bool makeDefault;
  final ValueChanged<RuntimeProfile?> onPicked;
  final ValueChanged<RuntimeProfile> onStart;
  final Widget Function(String? editor, Widget content) frame;

  @override
  State<AgentsSettings> createState() => AgentsSettingsState();
}

class AgentsSettingsState extends State<AgentsSettings> {
  WorkbenchController get _controller => widget.controller;
  GlobalKey<_ProfileFormState> _editor = GlobalKey();
  _ProfileDraft? _draft;
  String? _error;
  bool _busy = false;
  bool _confirming = false;

  @override
  void initState() {
    super.initState();
    final kind = widget.newKind;
    if (kind != null) {
      _draft = _ProfileDraft(
        _controller.newProfileId(),
        kind: kind,
        lockKind: true,
        makeDefault: widget.makeDefault,
      );
    }
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    await _controller.refreshRuntimes();
    if (!mounted || widget.profileId == null || _draft != null) return;
    final id = widget.profileId!;
    final list = _controller.runtimes;
    if (list == null) return;
    final profile = list.profiles.where((p) => p.id == id).firstOrNull;
    if (profile == null) {
      setState(() => _error = 'Runtime profile $id no longer exists.');
    } else {
      _openDraft(profile.runtimeKind, profile: profile);
    }
  }

  Future<bool> confirmDiscard() async {
    if (_confirming) return false;
    if (_editor.currentState?.dirty != true) return true;
    _confirming = true;
    try {
      return await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Discard changes?'),
              content: const Text(
                'Changes to this profile have not been saved.',
              ),
              actions: [
                TextButton(
                  autofocus: true,
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Keep editing'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Discard'),
                ),
              ],
            ),
          ) ??
          false;
    } finally {
      _confirming = false;
    }
  }

  Future<void> returnToList() async {
    if (_draft == null || !await confirmDiscard() || !mounted) return;
    if (widget.newKind != null) {
      widget.onPicked(null);
      return;
    }
    setState(() => _draft = null);
  }

  void _openDraft(
    String kind, {
    RuntimeProfile? profile,
    bool copy = false,
    bool lockKind = false,
  }) {
    final existing = profile != null && !copy;
    setState(() {
      _error = null;
      _editor = GlobalKey();
      _draft = _ProfileDraft(
        existing ? profile.id : _controller.newProfileId(),
        kind: kind,
        profile: profile,
        copy: copy,
        lockKind: existing || lockKind,
      );
    });
  }

  void _saved(RuntimeProfile profile) {
    if (widget.newKind != null) {
      widget.onPicked(profile);
    } else {
      setState(() => _draft = null);
    }
  }

  Future<void> _mutate(Future<RuntimeListResult> Function() operation) async {
    if (_busy || !_controller.connected) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await operation();
    } on RpcException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.message.isEmpty ? error.reason : error.message,
        );
      }
    } on ConnectionClosedException {
      if (mounted) setState(() => _error = 'The host is not connected.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final draft = _draft;
      if (draft != null) {
        return widget.frame(
          draft.copy
              ? 'Copy ${draft.profile!.name}'
              : draft.profile?.name ??
                    'Add ${WorkbenchController.runtimeLabel(draft.kind)} profile',
          _ProfileForm(
            key: _editor,
            draft: draft,
            controller: _controller,
            onCancel: returnToList,
            onSaved: _saved,
            onCopy: (profile) =>
                _openDraft(profile.runtimeKind, profile: profile, copy: true),
          ),
        );
      }
      final list = _controller.runtimes;
      final unavailable = _controller.agentsUnavailableReason;
      if (unavailable != null || list == null) {
        return widget.frame(
          null,
          Align(
            alignment: AlignmentDirectional.topStart,
            child: Text(
              !_controller.connected
                  ? 'The host is needed to show and edit agent settings.'
                  : unavailable ??
                        _controller.runtimeListError ??
                        'Loading agent settings…',
            ),
          ),
        );
      }
      final kinds = <String>{
        ...supportedRuntimeKinds,
        ...list.profiles.map((profile) => profile.runtimeKind),
      };
      return widget.frame(
        null,
        ListView(
          key: const Key('settings-runtime-list'),
          padding: EdgeInsets.zero,
          children: [
            _levelCard(context, list),
            SizedBox(height: KumikoTheme.of(context).spacing.blockGap),
            Text(
              'Runtime profiles',
              style: settingsOverviewTitle(KumikoTheme.of(context)),
            ),
            if ((_error ?? _controller.runtimeListError) case final error?)
              _ErrorText(error),
            for (final kind in kinds) _group(context, list, kind),
            SizedBox(height: KumikoTheme.of(context).spacing.rowInset),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                key: const Key('add-runtime-profile'),
                style: _settingsActionStyle(KumikoTheme.of(context)),
                onPressed: _busy ? null : () => _openDraft('claude-code'),
                child: const Text('Add profile'),
              ),
            ),
          ],
        ),
      );
    },
  );

  static const _outcomeOrder = ['claude-code', 'omp', 'codex'];

  Widget _levelCard(BuildContext context, RuntimeListResult list) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    return Container(
      key: const Key('settings-permissions-card'),
      padding: EdgeInsets.symmetric(
        horizontal: space.blockGap,
        vertical: space.inline,
      ),
      decoration: BoxDecoration(
        color: theme.surfaces.raised,
        border: Border.all(color: theme.edges.subtle),
        borderRadius: BorderRadius.circular(theme.radius.large),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _levelPicker(context, list),
          SizedBox(height: space.xs),
          Text(
            'What an agent may do without asking. A profile can set its own level instead.',
            style: settingsOverviewText(theme)
                .copyWith(color: theme.text.muted),
          ),
          SizedBox(height: space.rowInset),
          Wrap(
            spacing: space.indent,
            runSpacing: space.xs,
            children: [
              for (final kind in _outcomeOrder)
                _levelOutcome(context, list, kind, list.level),
            ],
          ),
        ],
      ),
    );
  }

  Widget _levelPicker(BuildContext context, RuntimeListResult list) {
    final active = list.level;
    final theme = KumikoTheme.of(context);
    final spacing = KumikoTheme.of(context).spacing;
    return Row(
      children: [
        Expanded(
          child: Text(
            'Permissions for all agents',
            style: settingsOverviewTitle(theme),
          ),
        ),
        PopupMenuButton<PermissionLevel>(
          key: const Key('agents-permissions'),
          tooltip: 'Permissions for all agents',
          initialValue: active,
          enabled: !_busy,
          onSelected: (level) {
            if (level != active) {
              unawaited(
                _mutate(() => _controller.setAgentsPermissionLevel(level)),
              );
            }
          },
          constraints: const BoxConstraints(
            minWidth: LayoutGeometry.settingsPermissionMinWidth,
            maxWidth: LayoutGeometry.settingsPermissionMaxWidth,
          ),
          itemBuilder: (_) => [
            for (final level in PermissionLevel.values)
              PopupMenuItem(
                key: Key('agents-permission-${level.name}'),
                value: level,
                child: Semantics(
                  selected: level == active,
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: spacing.sm),
                    child: Row(
                      children: [
                        SizedBox(
                          width: spacing.icon + spacing.sm,
                          child: level == active
                              ? const Icon(Icons.check)
                              : null,
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                level.label,
                                style: _permissionStyle(theme, level),
                              ),
                              for (final kind in _outcomeOrder)
                                _levelOutcome(context, list, kind, level),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
          child: Container(
            constraints: const BoxConstraints(
              minHeight: settingsPermissionPickerHeight,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: settingsInlineButtonInset,
            ),
            decoration: BoxDecoration(
              color: theme.surfaces.sunken,
              border: Border.all(color: theme.edges.subtle),
              borderRadius: BorderRadius.circular(theme.radius.small),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(active.label, style: _permissionStyle(theme, active)),
                const SizedBox(width: settingsCaretGap),
                Icon(
                  Icons.expand_more,
                  size: settingsCaretSize,
                  color: theme.text.muted,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  TextStyle _permissionStyle(KumikoTheme theme, PermissionLevel level) =>
      settingsOverviewValue(theme).copyWith(
        color: level == PermissionLevel.fullAccess
            ? theme.status.warning.foreground
            : theme.text.primary,
      );

  RuntimeSettings? _storedOutcome(RuntimeListResult list, String kind) {
    for (final profile in list.profiles) {
      if (profile.runtimeKind == kind && profile.permissions == null) {
        final status = list.statuses[profile.id]?.settings;
        if (status != null) return status;
      }
    }
    return null;
  }

  Widget _levelOutcome(
    BuildContext context,
    RuntimeListResult list,
    String kind,
    PermissionLevel requested,
  ) {
    final theme = KumikoTheme.of(context);
    final label = WorkbenchController.runtimeLabel(kind);
    final applied = requested == list.level ? _storedOutcome(list, kind) : null;
    final actual = kind == 'codex' && !_controller.codexSessionSettings
        ? null
        : switch (applied) {
            RuntimeSettingsApplied(:final level) => level,
            RuntimeSettingsNotApplied() => null,
            null => runtimePermissionLevel(
              kind,
              requested,
              codexSettings: _controller.codexSessionSettings,
            ),
          };
    final prefix = actual == null || actual == requested
        ? '$label: '
        : '$label uses ';
    return Text.rich(
      TextSpan(
        text: prefix,
        children: [
          if (actual == null)
            TextSpan(
              text: kind == 'codex' ? 'from your Codex config' : 'not applied',
              style: settingsOverviewValue(theme),
            )
          else ...[
            TextSpan(
              text: actual.label,
              style: _permissionStyle(theme, actual),
            ),
            if (actual != requested) const TextSpan(text: ' instead'),
          ],
        ],
      ),
      style: settingsOverviewText(theme).copyWith(color: theme.text.secondary),
    );
  }

  Widget _group(BuildContext context, RuntimeListResult list, String kind) {
    final supported = supportedRuntimeKinds.contains(kind);
    final label = supported ? WorkbenchController.runtimeLabel(kind) : kind;
    final entry = list.defaultFor(kind);
    final name = entry?.profileName ?? entry?.profileId;
    final theme = KumikoTheme.of(context);
    final profiles = list.profiles
        .where((profile) => profile.runtimeKind == kind)
        .toList();
    return Column(
      key: Key('runtime-group-$kind'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(height: theme.spacing.hairline),
        Padding(
          padding: EdgeInsets.only(
            top: theme.spacing.sm,
            bottom: theme.spacing.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: settingsOverviewTitle(theme, provider: true),
                ),
              ),
              if (supported)
                Expanded(
                  child: Text(
                    entry?.available == true
                        ? 'default: ${name ?? 'Unknown'}'
                        : name == null
                        ? 'No default profile'
                        : 'Default missing: $name',
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: settingsOverviewText(theme)
                        .copyWith(color: theme.text.muted),
                  ),
                ),
            ],
          ),
        ),
        if (!supported)
          Text('This version cannot run $kind. Stored profiles are read-only.'),
        for (final profile in profiles)
          _profileRow(list, profile, entry, supported),
        for (final row in list.retainedEdits)
          if (row.runtimeKind == kind)
            ListTile(
              title: Text(row.name),
              subtitle: Text(
                row.reason == RuntimeRetainedEditReason.notDetected
                    ? 'Not detected in this host run; edits are kept.'
                    : 'Detected profile is over the limit; edits are kept.',
              ),
              trailing: TextButton(
                key: _actionKey(_RowAction.reset, row.id),
                onPressed: _busy
                    ? null
                    : () => _mutate(
                        () => _controller.resetRuntimeProfile(row.id),
                      ),
                child: const Text('Reset'),
              ),
            ),
        if (supported && profiles.isEmpty) Text(runtimeInstallGuidance(kind)),
        if (supported && profiles.isEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: Key('add-runtime-$kind'),
              onPressed: _busy ? null : () => _openDraft(kind, lockKind: true),
              child: Text('Add $label profile'),
            ),
          ),
      ],
    );
  }

  Widget _profileRow(
    RuntimeListResult list,
    RuntimeProfile profile,
    RuntimeDefault? entry,
    bool supported,
  ) {
    final status = list.statuses[profile.id];
    final effective = status?.settings;
    final requested = profile.permissions ?? list.level;
    final actual =
        profile.runtimeKind == 'codex' && !_controller.codexSessionSettings
        ? null
        : switch (effective) {
            RuntimeSettingsApplied(:final level) => level,
            RuntimeSettingsNotApplied() => null,
            null => runtimePermissionLevel(
              profile.runtimeKind,
              requested,
              codexSettings: _controller.codexSessionSettings,
            ),
          };
    final replaced = effective is RuntimeSettingsApplied
        ? effective.inPlaceOf
        : requested;
    final flags =
        status?.managedArguments.map((flag) => flag.flag).toList() ??
        matchManagedArguments(
          profile.runtimeKind,
          launchArgs(profile),
          codexSettings: _controller.codexSessionSettings,
        ).map((m) => m.argument.flag).toList();
    final isDefault =
        supported && entry?.available == true && entry?.profileId == profile.id;
    final startUnavailable = !supported
        ? null
        : _controller.selectedWorkspace == null
        ? 'Select a project folder to start a chat.'
        : _controller.launchBlockedReason(_controller.selectedWorkspace) ??
              _controller.runtimeUnavailableReason(profile.runtimeKind) ??
              (flags.isEmpty
                  ? null
                  : 'Edit this profile to resolve managed arguments.');
    final actions = <_RowAction>[
      if (supported) ...[
        if (!isDefault && flags.isEmpty) _RowAction.setDefault,
        _RowAction.edit,
      ],
      _RowAction.copy,
      if (profile.isBuiltin) ...[
        if (supported && status?.edited == true) _RowAction.reset,
      ] else
        _RowAction.remove,
    ];
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    final shortCommand = _shortCommand(profile);
    final edited = profile.isBuiltin && status?.edited == true;
    final longActionSet = edited || actions.length > 3;
    final label = settingsOverviewText(theme);
    final toolStyle = _settingsActionStyle(theme);
    final badges = [
      if (isDefault) _profileBadge(theme, 'default', highlight: true),
      if (edited) _profileBadge(theme, 'changed'),
    ];
    final rowStart = !supported
        ? null
        : Tooltip(
            message: startUnavailable ?? 'Start with ${profile.name}',
            child: OutlinedButton(
              key: _actionKey(_RowAction.start, profile.id),
              onPressed: _busy || startUnavailable != null
                  ? null
                  : () => widget.onStart(profile),
              style: toolStyle,
              child: const Text('Start'),
            ),
          );
    return _RuntimeHoverRow(
      key: Key('runtime-row-${profile.id}'),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: space.rowInset,
          vertical: settingsProfileRowInset,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              flex: longActionSet ? 5 : 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: space.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        profile.name,
                        style: settingsSelectorText(theme)
                            .copyWith(color: theme.text.primary),
                      ),
                      Tooltip(
                        message: profile.executable,
                        child: Text(
                          shortCommand,
                          style: theme.typography.mono.copyWith(
                            color: theme.text.muted,
                            fontSize: label.fontSize,
                          ),
                        ),
                      ),
                      if (widget.narrow) ...badges,
                    ],
                  ),
                  if (supported)
                    if (actual == null)
                      Text(
                        profile.runtimeKind == 'codex' &&
                                !_controller.codexSessionSettings
                            ? 'Model, Effort, Permissions from your Codex config'
                            : 'Model, Effort, Permissions not applied',
                        style: label.copyWith(color: theme.text.muted),
                      )
                    else
                      Wrap(
                        spacing: space.xs,
                        children: [
                          _summary(
                            theme,
                            'Model ',
                            profile.model ?? 'agent default',
                          ),
                          _summary(
                            theme,
                            '· Effort ',
                            profile.reasoningEffort?.name ?? 'default',
                          ),
                          Text.rich(
                            TextSpan(
                              text: '· Permissions ',
                              children: [
                                TextSpan(
                                  text: profile.permissions == null
                                      ? 'all agents (${actual.label})'
                                      : actual.label,
                                  style: _permissionStyle(theme, actual),
                                ),
                                if (replaced != null && replaced != actual) ...[
                                  const TextSpan(text: ' instead of '),
                                  TextSpan(
                                    text: replaced.label,
                                    style: _permissionStyle(theme, replaced),
                                  ),
                                ],
                              ],
                            ),
                            style: label.copyWith(color: theme.text.muted),
                          ),
                        ],
                      ),
                  if (flags.isNotEmpty)
                    _ErrorText('Managed arguments: ${flags.join(', ')}'),
                ],
              ),
            ),
            SizedBox(width: space.rowInset),
            if (widget.narrow) ...[
              ?rowStart,
              PopupMenuButton<_RowAction>(
                key: Key('runtime-more-${profile.id}'),
                tooltip: 'More',
                enabled: !_busy,
                onSelected: (action) => _action(profile, action),
                itemBuilder: (_) => [
                  for (final action in actions)
                    PopupMenuItem(
                      key: _actionKey(action, profile.id),
                      value: action,
                      child: Text(_labels[action]!),
                    ),
                ],
                child: Padding(
                  padding: EdgeInsets.all(space.sm),
                  child: const Text('More'),
                ),
              ),
            ] else
              Expanded(
                flex: longActionSet ? 4 : 2,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: space.xs,
                  runSpacing: space.xs,
                  children: [
                    ...badges,
                    ?rowStart,
                    for (final action in actions)
                      TextButton(
                        key: _actionKey(action, profile.id),
                        onPressed: _busy
                            ? null
                            : () => _action(profile, action),
                        style: toolStyle,
                        child: Text(
                          action == _RowAction.copy && supported
                              ? 'Copy'
                              : _labels[action]!,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _shortCommand(RuntimeProfile profile) {
    final kind = profile.runtimeKind;
    if (kind == 'claude-code') {
      final program = profile.isBuiltin
          ? profile.program
          : profile.env[claudeProgramEnvKey];
      return program == null || program.isEmpty
          ? 'claude'
          : p.windows.basename(program);
    }
    if (profile.isBuiltin) return kind;
    return p.windows.basename(profile.executable);
  }

  Widget _profileBadge(
    KumikoTheme theme,
    String text, {
    bool highlight = false,
  }) => DecoratedBox(
    decoration: BoxDecoration(
      color: highlight ? theme.accentSoft : theme.surfaces.selected,
      borderRadius: BorderRadius.circular(theme.radius.pill),
    ),
    child: Padding(
      padding: EdgeInsets.symmetric(
        horizontal: theme.spacing.sm,
        vertical: theme.spacing.hairline,
      ),
      child: Text(
        text,
        style: theme.typography.material.labelSmall!.copyWith(
          color: highlight ? theme.accent : theme.text.muted,
        ),
      ),
    ),
  );

  Widget _summary(KumikoTheme theme, String label, String value) => Text.rich(
    TextSpan(
      text: label,
      children: [TextSpan(text: value, style: settingsOverviewValue(theme))],
    ),
    style: settingsOverviewText(theme).copyWith(color: theme.text.muted),
  );

  void _action(RuntimeProfile profile, _RowAction action) {
    switch (action) {
      case _RowAction.start:
        widget.onStart(profile);
      case _RowAction.edit:
        _openDraft(profile.runtimeKind, profile: profile);
      case _RowAction.copy:
        final kind = profile.runtimeKind;
        _openDraft(
          supportedRuntimeKinds.contains(kind) ? kind : 'claude-code',
          profile: profile,
          copy: true,
        );
      case _RowAction.reset:
        unawaited(_mutate(() => _controller.resetRuntimeProfile(profile.id)));
      case _RowAction.remove:
        unawaited(_mutate(() => _controller.removeRuntimeProfile(profile.id)));
      case _RowAction.setDefault:
        unawaited(
          _mutate(
            () => _controller.setDefaultRuntimeProfile(
              profile.id,
              profile.runtimeKind,
            ),
          ),
        );
    }
  }
}

class _RuntimeHoverRow extends StatefulWidget {
  const _RuntimeHoverRow({super.key, required this.child});
  final Widget child;

  @override
  State<_RuntimeHoverRow> createState() => _RuntimeHoverRowState();
}

class _RuntimeHoverRowState extends State<_RuntimeHoverRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: ColoredBox(
        color: _hover ? settingsRowHover(theme) : theme.surfaces.base,
        child: widget.child,
      ),
    );
  }
}

final class _ProfileDraft {
  _ProfileDraft(
    this.id, {
    required this.kind,
    this.profile,
    this.copy = false,
    this.lockKind = false,
    this.makeDefault = false,
  });

  final String id;
  final String kind;
  final RuntimeProfile? profile;
  final bool copy;
  final bool lockKind;
  final bool makeDefault;

  bool get builtin => !copy && (profile?.isBuiltin ?? false);
  bool get claudeBuiltin => builtin && kind == 'claude-code';
  List<String> get baseArgs =>
      builtin ? profile!.baseArgs ?? const [] : const [];
  List<String> get args =>
      copy ? launchArgs(profile!) : profile?.args ?? const [];
  Map<String, String> get env =>
      copy ? launchEnv(profile!) : profile?.env ?? const {};
  String get name => copy
      ? '${clampUtf8(profile!.name, maxProfileNameBytes - 5)} copy'
      : profile?.name ?? '';
  String get command =>
      claudeBuiltin ? profile!.program ?? '' : profile?.executable ?? '';
}

enum _ModelChoice { agent, other }

class _ProfileForm extends StatefulWidget {
  const _ProfileForm({
    super.key,
    required this.draft,
    required this.controller,
    required this.onCancel,
    required this.onSaved,
    required this.onCopy,
  });
  final _ProfileDraft draft;
  final WorkbenchController controller;
  final VoidCallback onCancel;
  final ValueChanged<RuntimeProfile> onSaved;
  final ValueChanged<RuntimeProfile> onCopy;

  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  _ProfileDraft get _draft => widget.draft;
  WorkbenchController get _controller => widget.controller;
  late String _kind = _draft.kind;
  late PermissionLevel? _level = _draft.profile?.permissions;
  late ReasoningEffort? _effort = _draft.profile?.reasoningEffort;
  late bool _makeDefault = _draft.makeDefault;
  late final _name = TextEditingController(text: _draft.name);
  late final _command = TextEditingController(text: _draft.command);
  late final _args = TextEditingController(text: _draft.args.join('\n'));
  late final _env = TextEditingController(text: _envText(_draft.env));
  late final _model = TextEditingController(text: _draft.profile?.model ?? '');
  late List<String>? _keptArgs =
      _draft.args.any((arg) => arg.isEmpty || _breaksLine(arg))
      ? _draft.args
      : null;
  late final Map<String, String>? _keptEnv =
      _draft.env.entries.any(
        (entry) => _breaksLine(entry.key) || _breaksLine(entry.value),
      )
      ? _draft.env
      : null;
  bool _otherModel = false;
  Object? _saveAttempt;
  int? _saveGeneration;
  String? _error;
  Map<String, String> _errors = const {};
  final _fieldAnchors = <String, GlobalKey>{};

  void _revealFieldError() {
    final field = const [
      'name',
      'executable',
      'model',
      'args',
      'env',
    ].where(_errors.containsKey).firstOrNull;
    if (field == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_errors.containsKey(field)) return;
      final target = _fieldAnchors[field]?.currentContext;
      if (target != null) unawaited(Scrollable.ensureVisible(target));
    });
  }

  bool get dirty =>
      _name.text != _draft.name ||
      _command.text != _draft.command ||
      _args.text != _draft.args.join('\n') ||
      _env.text != _envText(_draft.env) ||
      _model.text != (_draft.profile?.model ?? '') ||
      _level != _draft.profile?.permissions ||
      _effort != _draft.profile?.reasoningEffort ||
      _makeDefault != _draft.makeDefault ||
      _kind != _draft.kind;

  static bool _breaksLine(String value) =>
      value.contains('\n') || value.contains('\r');
  static String _envText(Map<String, String> env) =>
      env.entries.map((entry) => '${entry.key}=${entry.value}').join('\n');

  bool get _appliesSettings =>
      runtimePermissionLevel(
        _kind,
        PermissionLevel.ask,
        codexSettings: _controller.codexSessionSettings,
      ) !=
      null;
  bool get _currentAttempt =>
      _saveAttempt != null &&
      _saveGeneration == _controller.runtimeHostGeneration;
  bool get _outcomeUnknown => _saveAttempt != null && !_currentAttempt;
  List<String> get _editableArgs =>
      _keptArgs ??
      _args.text.split('\n').where((arg) => arg.isNotEmpty).toList();

  @override
  void dispose() {
    for (final field in [_name, _command, _args, _env, _model]) {
      field.dispose();
    }
    super.dispose();
  }

  void _changed() => setState(() {
    _error = null;
    _errors = const {};
  });

  RuntimeProfile? _validate() {
    final errors = <String, String>{};
    final env = <String, String>{...?_keptEnv};
    if (_keptEnv == null) {
      for (final line in _env.text.split('\n')) {
        if (line.trim().isEmpty) continue;
        final separator = line.indexOf('=');
        if (separator <= 0) {
          errors['env'] =
              'Environment must be NAME=value, with a nonempty name.';
        } else {
          env[line.substring(0, separator)] = line.substring(separator + 1);
        }
      }
    }
    final command = _command.text.trim();
    final model = _model.text.isEmpty ? null : _model.text;
    final definition = RuntimeProfileDefinition(
      id: _draft.id,
      name: _name.text.trim(),
      runtimeKind: _kind,
      executable: _draft.claudeBuiltin ? _draft.profile!.executable : command,
      args: _editableArgs,
      env: env,
      model: model,
      reasoningEffort: _effort,
      permissions: _level,
    );
    for (final issue in definition.validate(
      codexSettings: _controller.codexSessionSettings,
    )) {
      errors[issue.field] = issue.message;
    }
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      _revealFieldError();
      return null;
    }
    return RuntimeProfile(
      id: definition.id,
      name: definition.name,
      runtimeKind: _kind,
      executable: definition.executable,
      args: definition.args,
      env: env,
      baseArgs: _draft.builtin ? _draft.baseArgs : null,
      program: _draft.claudeBuiltin && command.isNotEmpty ? command : null,
      model: model,
      reasoningEffort: _effort,
      permissions: _level,
    );
  }

  Future<void> _save() async {
    final profile = _validate();
    if (profile == null) return;
    final attempt = Object();
    setState(() {
      _saveAttempt = attempt;
      _saveGeneration = _controller.runtimeHostGeneration;
      _error = null;
      _errors = const {};
    });
    try {
      final saved = await _controller.saveRuntimeProfile(
        profile,
        makeDefault: _makeDefault,
      );
      if (mounted && identical(_saveAttempt, attempt)) widget.onSaved(saved);
    } on RpcException catch (error) {
      if (!mounted || !identical(_saveAttempt, attempt)) return;
      final message = error.message.isEmpty ? error.reason : error.message;
      setState(() {
        final field = error.data['field'];
        if (field is String &&
            const {
              'name',
              'executable',
              'program',
              'args',
              'env',
              'model',
            }.contains(field)) {
          _errors = {
            if (field == 'program') 'executable': message else field: message,
          };
        } else {
          _error = message;
        }
      });
      _revealFieldError();
    } on ConnectionClosedException {
      if (mounted && identical(_saveAttempt, attempt)) {
        setState(
          () => _error =
              'The host did not answer. The save may or may not have happened.',
        );
      }
    } finally {
      if (mounted && identical(_saveAttempt, attempt)) {
        setState(() => _saveAttempt = null);
      }
    }
  }

  void _fix(List<ManagedArgumentMatch> matches, {String? value}) {
    final baseLength = _draft.baseArgs.length;
    final args = _editableArgs;
    final remaining = <String>[];
    var start = 0;
    for (final match in matches) {
      final index = match.start - baseLength;
      remaining.addAll(args.getRange(start, index));
      start = match.end - baseLength;
    }
    remaining.addAll(args.getRange(start, args.length));
    setState(() {
      _keptArgs = remaining.any((arg) => arg.isEmpty || _breaksLine(arg))
          ? remaining
          : null;
      _args.text = remaining.join('\n');
      _errors = const {};
      if (value != null) {
        switch (matches.first.argument.field) {
          case ManagedProfileField.model:
            _model.text = value;
            _otherModel =
                !(_controller.runtimes?.models[_kind]?.contains(value) ??
                    false);
          case ManagedProfileField.reasoningEffort:
            _effort = ReasoningEffort.values.byName(value);
          case ManagedProfileField.permissions:
            _level = PermissionLevel.values.byName(value);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final spacing = theme.spacing;
    final selectorStyle = settingsSelectorText(theme);
    final list = _controller.runtimes;
    final isDefault = list?.defaultFor(_kind)?.profileId == _draft.id;
    final enabled = _controller.connected && !_currentAttempt;
    final args = _editableArgs;
    final composed = _draft.baseArgs.isEmpty
        ? args
        : [..._draft.baseArgs, ...args];
    final matches = matchManagedArguments(
      _kind,
      composed,
      codexSettings: _controller.codexSessionSettings,
    ).toList();
    final models = list?.models[_kind] ?? const <String>[];
    final chooseModel = _appliesSettings && models.isNotEmpty;
    final otherModel =
        _otherModel ||
        (_model.text.isNotEmpty && !models.contains(_model.text));
    final fieldError = _errors['profile'] ?? _errors['runtimeKind'];
    final inherited =
        'Follow all agents (${list?.level.label ?? 'unavailable'})';
    const fromConfig = 'From your Codex config';
    return SingleChildScrollView(
      padding: EdgeInsets.zero,
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LayoutGeometry.settingsFormWidth,
          ),
          child: Column(
            key: const Key('settings-profile-grid'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_draft.lockKind)
                DropdownButtonFormField<String>(
                  key: const Key('runtime-kind'),
                  initialValue: _kind,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Runtime kind'),
                  items: [
                    for (final kind in supportedRuntimeKinds)
                      DropdownMenuItem(
                        value: kind,
                        child: Text(switch (kind) {
                          'omp' => 'OMP native RPC',
                          'codex' => 'Codex native App Server',
                          _ => 'Claude Code · ACP adapter',
                        }),
                      ),
                  ],
                  onChanged: !enabled || _draft.lockKind
                      ? null
                      : (kind) => setState(() {
                          _kind = kind!;
                          _errors = const {};
                        }),
                ),
              if (_draft.claudeBuiltin)
                Text('Detected adapter: ${_draft.profile!.executable}'),
              if (_kind == 'claude-code' && !_draft.builtin)
                const Text(
                  'Example adapter argument: @agentclientprotocol/claude-agent-acp@<version>',
                ),
              _field('name', 'Name', _name, enabled),
              _field(
                'executable',
                'Command',
                _command,
                enabled,
                helper: _draft.claudeBuiltin
                    ? 'Leave blank to use the detected Claude Code command.'
                    : null,
              ),
              if (chooseModel)
                _gridField(
                  'Model',
                  DropdownButtonFormField<Object>(
                    key: const Key('runtime-model-choice'),
                    initialValue: otherModel
                        ? _ModelChoice.other
                        : _model.text.isEmpty
                        ? _ModelChoice.agent
                        : _model.text,
                    isExpanded: true,
                    decoration: _compactInput(),
                    style: selectorStyle,
                    icon: const SizedBox.shrink(),
                    selectedItemBuilder: (_) => [
                      _selectorValue(theme, 'Agent’s choice'),
                      for (final model in models) _selectorValue(theme, model),
                      _selectorValue(theme, 'Other...'),
                    ],
                    items: [
                      const DropdownMenuItem(
                        value: _ModelChoice.agent,
                        child: Text('Agent’s choice'),
                      ),
                      for (final model in models)
                        DropdownMenuItem(value: model, child: Text(model)),
                      const DropdownMenuItem(
                        value: _ModelChoice.other,
                        child: Text('Other...'),
                      ),
                    ],
                    onChanged: !enabled
                        ? null
                        : (value) => setState(() {
                            _otherModel = value == _ModelChoice.other;
                            if (!_otherModel) {
                              _model.text = value is String ? value : '';
                            }
                            _errors = const {};
                          }),
                  ),
                  controlWidth: settingsSelectorWidth,
                ),
              if (!chooseModel || otherModel)
                _field(
                  'model',
                  chooseModel ? 'Custom model' : 'Model',
                  _model,
                  enabled && _appliesSettings,
                  hint: _appliesSettings ? null : fromConfig,
                  controlWidth: _appliesSettings
                      ? settingsSelectorWidth
                      : settingsConfigSelectorWidth,
                ),
              _gridField(
                'Reasoning effort',
                DropdownButtonFormField<String>(
                  key: ValueKey(
                    'runtime-profile-effort-${_effort?.name ?? 'agent'}',
                  ),
                  initialValue: _appliesSettings ? _effort?.name ?? '' : null,
                  disabledHint: _selectorValue(theme, fromConfig),
                  isExpanded: true,
                  decoration: _compactInput(),
                  style: selectorStyle,
                  icon: const SizedBox.shrink(),
                  selectedItemBuilder: (_) => [
                    _selectorValue(theme, 'Agent’s choice'),
                    for (final effort in ReasoningEffort.values)
                      _selectorValue(theme, effort.name),
                  ],
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Agent’s choice'),
                    ),
                    for (final effort in ReasoningEffort.values)
                      DropdownMenuItem(
                        value: effort.name,
                        child: Text(effort.name),
                      ),
                  ],
                  onChanged: enabled && _appliesSettings
                      ? (value) => setState(
                          () => _effort = value == ''
                              ? null
                              : ReasoningEffort.values.byName(value!),
                        )
                      : null,
                ),
                controlWidth: _appliesSettings
                    ? settingsSelectorWidth
                    : settingsConfigSelectorWidth,
              ),
              _gridField(
                'Permissions',
                DropdownButtonFormField<String>(
                  key: ValueKey(
                    'runtime-profile-permissions-${_level?.name ?? 'follow'}',
                  ),
                  initialValue: _appliesSettings ? _level?.name ?? '' : null,
                  disabledHint: _selectorValue(theme, fromConfig),
                  isExpanded: true,
                  decoration: _compactInput(),
                  style: selectorStyle,
                  icon: const SizedBox.shrink(),
                  selectedItemBuilder: (_) => [
                    _selectorValue(theme, inherited),
                    for (final level in PermissionLevel.values)
                      _selectorValue(theme, level.label),
                  ],
                  items: [
                    DropdownMenuItem(
                      value: '',
                      child: Text(
                        inherited,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    for (final level in PermissionLevel.values)
                      DropdownMenuItem(
                        value: level.name,
                        child: Text(level.label),
                      ),
                  ],
                  onChanged: enabled && _appliesSettings
                      ? (value) => setState(
                          () => _level = value == ''
                              ? null
                              : PermissionLevel.values.byName(value!),
                        )
                      : null,
                ),
                controlWidth: _appliesSettings
                    ? settingsPermissionsSelectorWidth
                    : settingsConfigSelectorWidth,
              ),
              if (!_appliesSettings)
                _gridField(
                  '',
                  Text(
                    'Codex uses its own config for Model, Reasoning effort and Permissions.',
                    style: theme.typography.material.labelMedium!.copyWith(
                      color: theme.text.muted,
                    ),
                  ),
                ),
              _field(
                'args',
                'Arguments',
                _args,
                enabled,
                multiline: true,
                hint: 'None',
                kept: _keptArgs != null,
              ),
              if (_draft.baseArgs.isNotEmpty)
                Text(
                  'Detected arguments (read-only): ${_draft.baseArgs.join(' ')}',
                ),
              if (matches.isNotEmpty) ...[
                for (final match in matches)
                  _ErrorText(
                    '${composed.getRange(match.start, match.end).join(' ')} sets ${match.argument.field.label}.',
                  ),
                Wrap(
                  spacing: spacing.sm,
                  children: [
                    for (final field in ManagedProfileField.values)
                      if (matches
                              .where((match) => match.argument.field == field)
                              .toList()
                          case final group when group.isNotEmpty)
                        if (group.first.conversion case final value?
                            when group.every(
                              (m) =>
                                  m.conversion == value &&
                                  m.start >= _draft.baseArgs.length,
                            ))
                          TextButton(
                            onPressed: enabled
                                ? () => _fix(group, value: value)
                                : null,
                            child: Text(
                              'Use ${field == ManagedProfileField.permissions ? PermissionLevel.values.byName(value).label : value} for this profile',
                            ),
                          ),
                    TextButton(
                      onPressed:
                          enabled &&
                              matches.every(
                                (m) => m.start >= _draft.baseArgs.length,
                              )
                          ? () => _fix(matches)
                          : null,
                      child: const Text('Remove the argument'),
                    ),
                  ],
                ),
              ],
              _field(
                'env',
                'Environment, NAME=value per line',
                _env,
                enabled,
                multiline: true,
                kept: _keptEnv != null,
              ),
              CheckboxListTile(
                key: const Key('make-runtime-default'),
                title: Text('Make it the default', style: selectorStyle),
                value: isDefault || _makeDefault,
                onChanged: !enabled || isDefault
                    ? null
                    : (value) => setState(() => _makeDefault = value!),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              if (fieldError != null) _ErrorText(fieldError),
              if (_outcomeUnknown)
                const _ErrorText(
                  'The host did not answer. The save may or may not have happened.',
                ),
              if (_error case final error?) _ErrorText(error),
              if (!_controller.connected)
                const _ErrorText(
                  'Save is disabled because the host is not connected.',
                ),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: spacing.sm,
                children: [
                  if (_draft.lockKind && _draft.profile != null)
                    TextButton(
                      key: const Key('runtime-copy-editing'),
                      onPressed: enabled && matches.isEmpty
                          ? () {
                              if (_validate() case final profile?) {
                                widget.onCopy(profile);
                              }
                            }
                          : null,
                      child: const Text('Copy as new profile'),
                    ),
                  TextButton(
                    key: const Key('runtime-profile-cancel'),
                    onPressed: widget.onCancel,
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    key: const Key('runtime-profile-save'),
                    onPressed: enabled && matches.isEmpty ? _save : null,
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    String id,
    String label,
    TextEditingController controller,
    bool enabled, {
    bool multiline = false,
    bool kept = false,
    String? helper,
    String? hint,
    double? controlWidth,
  }) => _gridField(
    label,
    TextField(
      key: Key('runtime-profile-$id'),
      controller: controller,
      style: KumikoTheme.of(context).typography.mono.copyWith(
        fontSize: settingsInputFontSize,
        letterSpacing: settingsInputLetterSpacing,
      ),
      enabled: enabled,
      onChanged: (_) => _changed(),
      readOnly: kept,
      minLines: multiline ? 2 : 1,
      maxLines: multiline ? null : 1,
      decoration: _compactInput(
        verticalInset: multiline
            ? settingsInputVerticalInset
            : settingsSingleLineInputInset,
        errorText: _errors[id],
        hintText: hint,
        helperText: kept
            ? 'Holds an empty entry or a line break; kept unchanged.'
            : helper,
      ),
    ),
    anchor: _fieldAnchors.putIfAbsent(id, GlobalKey.new),
    controlWidth: controlWidth,
  );

  InputDecoration _compactInput({
    double verticalInset = settingsInputVerticalInset,
    String? errorText,
    String? helperText,
    String? hintText,
  }) {
    final theme = KumikoTheme.of(context);
    final edge = OutlineInputBorder(
      borderSide: BorderSide(color: theme.edges.subtle),
      borderRadius: BorderRadius.circular(theme.radius.small),
    );
    return InputDecoration(
      isDense: true,
      filled: true,
      fillColor: theme.surfaces.sunken,
      enabledBorder: edge,
      disabledBorder: edge,
      constraints: const BoxConstraints(minHeight: settingsFieldControlHeight),
      contentPadding: EdgeInsets.symmetric(
        horizontal: settingsInlineButtonInset,
        vertical: verticalInset,
      ),
      errorText: errorText,
      helperText: helperText,
      hintText: hintText,
    );
  }

  Widget _selectorValue(KumikoTheme theme, String value) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      const SizedBox(width: settingsCaretGap),
      Icon(Icons.expand_more, size: settingsCaretSize, color: theme.text.muted),
    ],
  );

  Widget _gridField(
    String label,
    Widget control, {
    Key? anchor,
    double? controlWidth,
  }) {
    final theme = KumikoTheme.of(context);
    final spacing = theme.spacing;
    return Padding(
      key: anchor,
      padding: EdgeInsets.only(bottom: settingsFieldGap),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final style = settingsFieldLabel(theme);
          final text = Text(label, style: style);
          final size = style.fontSize!;
          final scaled = MediaQuery.textScalerOf(context).scale(size) / size;
          final field = Semantics(
            label: label,
            child: controlWidth == null
                ? control
                : Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SizedBox(
                      width: controlWidth * scaled,
                      child: control,
                    ),
                  ),
          );
          if (constraints.maxWidth <
              (settingsFieldLabelWidth + settingsFieldMinimumWidth) * scaled) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExcludeSemantics(child: text),
                SizedBox(height: spacing.xs),
                field,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: settingsFieldLabelWidth,
                child: Padding(
                  padding: EdgeInsets.only(top: spacing.sm),
                  child: ExcludeSemantics(child: text),
                ),
              ),
              const SizedBox(width: settingsFieldLabelGap),
              Expanded(child: field),
            ],
          );
        },
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);
  final String text;
  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(color: Theme.of(context).colorScheme.error));
}
