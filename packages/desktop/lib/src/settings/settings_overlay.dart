import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../layout_geometry.dart';
import '../theme/kumiko_theme.dart';
import '../theme/windows_caption.dart';
import '../workbench_controller.dart';
import 'agents_settings.dart';

class SettingsDestination {
  const SettingsDestination({
    this.profileId,
    this.newKind,
    this.makeDefault = false,
  });

  final String? profileId;
  final String? newKind;
  final bool makeDefault;
}

class _SettingsBand extends StatelessWidget {
  const _SettingsBand({
    required this.height,
    required this.palette,
    required this.onClose,
    required this.onAgents,
    required this.showWindowButtons,
  });

  final double height;
  final Map<Object?, Object?>? palette;
  final VoidCallback onClose;
  final VoidCallback onAgents;
  final bool showWindowButtons;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    return Material(
      color: captionColor(palette, 'background', theme.caption.background),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            SizedBox(
              width: settingsCaptionMenuWidth,
              child: PopupMenuButton<bool>(
                tooltip: 'Settings menu',
                icon: Icon(
                  Icons.menu,
                  color: captionColor(
                    palette,
                    'foreground',
                    theme.caption.foreground,
                  ),
                ),
                onSelected: (agents) => agents ? onAgents() : onClose(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: true, child: Text('Agents')),
                  PopupMenuItem(value: false, child: Text('Back to workbench')),
                ],
              ),
            ),
            Expanded(
              child: Text(
                'Kumiko — Settings',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: captionColor(
                    palette,
                    'foreground',
                    theme.caption.foreground,
                  ),
                ),
              ),
            ),
            SizedBox(
              width: settingsCaptionGearWidth,
              child: IconButton(
                key: const Key('settings-caption-gear'),
                tooltip: 'Close Settings',
                style: IconButton.styleFrom(
                  backgroundColor: captionColor(
                    palette,
                    'highlight',
                    theme.accent,
                  ),
                  foregroundColor: captionColor(
                    palette,
                    'highlightText',
                    theme.text.onAccent,
                  ),
                ),
                onPressed: onClose,
                icon: const Icon(Icons.settings),
              ),
            ),
            if (showWindowButtons)
              const SizedBox(width: settingsWindowButtonsWidth),
          ],
        ),
      ),
    );
  }
}

typedef SettingsSection = ({
  String id,
  String label,
  Widget Function(bool narrow) build,
});

/// The workbench owns the overlay and focus restoration; each section owns
/// its edits and its own discard guard.
class SettingsOverlay extends StatefulWidget {
  const SettingsOverlay({
    super.key,
    required this.controller,
    required this.destination,
    required this.onClose,
    required this.onStartProfile,
    this.windowsCaption,
  });

  final WorkbenchController controller;
  final SettingsDestination destination;
  final ValueChanged<RuntimeProfile?> onClose;
  final void Function(RuntimeProfile, String) onStartProfile;
  final WindowsSettingsCaption? windowsCaption;

  @override
  State<SettingsOverlay> createState() => SettingsOverlayState();
}

class SettingsOverlayState extends State<SettingsOverlay> {
  final _agents = GlobalKey<AgentsSettingsState>();
  final _focus = FocusScopeNode(debugLabel: 'Settings');
  var _selected = 'agents';
  late final List<SettingsSection> _sections = [
    (
      id: 'agents',
      label: 'Agents',
      build: (narrow) => AgentsSettings(
        key: _agents,
        controller: widget.controller,
        narrow: narrow,
        profileId: widget.destination.profileId,
        newKind: widget.destination.newKind,
        makeDefault: widget.destination.makeDefault,
        onPicked: (profile) => widget.onClose(profile),
        onStart: (profile) async {
          final workspace = widget.controller.selectedWorkspace;
          if (workspace == null || !await _canLeave() || !mounted) return;
          widget.onClose(null);
          widget.onStartProfile(profile, workspace);
        },
      ),
    ),
  ];

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<bool> _canLeave() async =>
      await (_agents.currentState?.confirmDiscard() ?? Future.value(true));

  Future<void> requestClose() async {
    if (await _canLeave() && mounted) widget.onClose(null);
  }

  Future<void> _select(String id) async {
    if (id == _selected) {
      await _agents.currentState?.returnToList();
      return;
    }
    if (await _canLeave() && mounted) setState(() => _selected = id);
  }

  @override
  Widget build(BuildContext context) {
    final spacing = KumikoTheme.of(context).spacing;
    final selected = _sections.firstWhere((section) => section.id == _selected);
    return Material(
      key: const Key('settings-page'),
      color: Theme.of(context).colorScheme.surface,
      child: FocusScope(
        node: _focus,
        autofocus: true,
        child: Focus(
          autofocus: true,
          skipTraversal: true,
          onKeyEvent: (_, event) {
            if (event is! KeyDownEvent ||
                event.logicalKey != LogicalKeyboardKey.escape ||
                ModalRoute.of(context)?.isCurrent == false) {
              return KeyEventResult.ignored;
            }
            unawaited(requestClose());
            return KeyEventResult.handled;
          },
          child: LayoutBuilder(
            builder: (context, bounds) {
              final narrow = bounds.maxWidth < LayoutGeometry.settingsWide;
              final content = selected.build(narrow);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.windowsCaption case final caption?)
                    ListenableBuilder(
                      listenable: caption,
                      builder: (context, _) {
                        final metrics = caption.metrics;
                        return metrics == null
                            ? const SizedBox.shrink()
                            : _SettingsBand(
                                height: metrics.height,
                                palette: metrics.systemColors,
                                onClose: requestClose,
                                onAgents: () => _select('agents'),
                                showWindowButtons: true,
                              );
                      },
                    )
                  else if (defaultTargetPlatform != TargetPlatform.windows)
                    _SettingsBand(
                      height: settingsCaptionHeight,
                      palette: null,
                      onClose: requestClose,
                      onAgents: () => _select('agents'),
                      showWindowButtons: false,
                    ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.lg,
                      vertical: spacing.sm,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Settings',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        Flexible(
                          child: TextButton(
                            onPressed: requestClose,
                            child: const Text('Back to workbench'),
                          ),
                        ),
                        IconButton(
                          key: const Key('close-settings'),
                          tooltip: 'Close Settings',
                          onPressed: requestClose,
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  if (narrow)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: PopupMenuButton<String>(
                        key: const Key('settings-section-menu'),
                        tooltip: 'Settings sections',
                        initialValue: _selected,
                        onSelected: _select,
                        itemBuilder: (_) => [
                          for (final section in _sections)
                            PopupMenuItem(
                              value: section.id,
                              child: Semantics(
                                selected: section.id == _selected,
                                child: Text(section.label),
                              ),
                            ),
                        ],
                        child: Padding(
                          padding: EdgeInsets.all(spacing.inline),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(selected.label),
                              const Icon(Icons.arrow_drop_down),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: narrow
                        ? content
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                width: LayoutGeometry.settingsSectionWidth,
                                child: ListView(
                                  key: const Key('settings-section-list'),
                                  children: [
                                    for (final section in _sections)
                                      ListTile(
                                        key: Key(
                                          'settings-section-${section.id}',
                                        ),
                                        title: Text(section.label),
                                        selected: section.id == _selected,
                                        onTap: () => _select(section.id),
                                      ),
                                  ],
                                ),
                              ),
                              const VerticalDivider(width: 1),
                              Expanded(child: content),
                            ],
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
