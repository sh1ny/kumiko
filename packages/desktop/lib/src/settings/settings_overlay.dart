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
    required this.compact,
  });

  final double height;
  final Map<Object?, Object?>? palette;
  final VoidCallback onClose;
  final VoidCallback onAgents;
  final bool showWindowButtons;
  final bool compact;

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
                key: compact ? const Key('settings-section-menu') : null,
                tooltip: 'Settings menu',
                icon: Icon(
                  Icons.menu,
                  size: settingsCaptionGlyphSize,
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
              child: Center(
                child: IconButton(
                  key: const Key('settings-caption-gear'),
                  tooltip: 'Close Settings',
                  style: IconButton.styleFrom(
                    minimumSize: const Size(
                      settingsCaptionGearVisualWidth,
                      settingsCaptionGearVisualHeight,
                    ),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(theme.radius.small),
                    ),
                    backgroundColor: captionColor(
                      palette,
                      'highlight',
                      theme.surfaces.selected,
                    ),
                    foregroundColor: captionColor(
                      palette,
                      'highlightText',
                      theme.accent,
                    ),
                  ),
                  onPressed: onClose,
                  icon: const Icon(
                    Icons.settings,
                    size: settingsCaptionGlyphSize,
                  ),
                ),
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
  Widget Function(bool narrow, Widget Function(String?, Widget) frame) build,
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
    this.restartHost,
    this.recovery,
    this.cleanupAction,
  });

  final WorkbenchController controller;
  final SettingsDestination destination;
  final ValueChanged<RuntimeProfile?> onClose;
  final void Function(RuntimeProfile, String) onStartProfile;
  final WindowsSettingsCaption? windowsCaption;
  final VoidCallback? restartHost;
  final Listenable? recovery;
  final Widget? Function()? cleanupAction;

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
      build: (narrow, frame) => AgentsSettings(
        frame: frame,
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
    final selected = _sections.firstWhere((section) => section.id == _selected);
    return Material(
      key: const Key('settings-page'),
      color: KumikoTheme.of(context).surfaces.base,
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
              return selected.build(
                narrow,
                (editor, content) =>
                    _frame(context, bounds, narrow, editor, content),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _frame(
    BuildContext context,
    BoxConstraints bounds,
    bool narrow,
    String? editor,
    Widget content,
  ) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    final short =
        editor != null &&
        bounds.maxHeight < LayoutGeometry.settingsShortEditorHeight;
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
                      compact: narrow,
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
            compact: narrow,
          ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!narrow) ...[
                SizedBox(
                  width: LayoutGeometry.settingsSectionWidth(bounds.maxWidth),
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          key: const Key('settings-section-list'),
                          padding: EdgeInsets.symmetric(
                            horizontal: settingsSectionListInset,
                            vertical: space.rowInset + space.xs,
                          ),
                          children: [
                            Padding(
                              padding: EdgeInsetsDirectional.only(
                                start: space.rowInset,
                                end: space.rowInset,
                                bottom: space.inline + space.xs,
                              ),
                              child: Text(
                                'Settings',
                                style: _heading(
                                  theme,
                                  settingsSidebarHeadingSize,
                                ),
                              ),
                            ),
                            for (final section in _sections)
                              _sectionRow(theme, section),
                          ],
                        ),
                      ),
                      if (!short)
                        Padding(
                          padding: EdgeInsets.all(space.rowInset),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextButton(
                                  key: const Key('settings-back'),
                                  onPressed: requestClose,
                                  style: TextButton.styleFrom(
                                    foregroundColor: theme.text.muted,
                                    textStyle: settingsOverviewText(theme),
                                  ),
                                  child: const Row(
                                    children: [
                                      Text('← '),
                                      Flexible(
                                        child: Text(
                                          'Back to workbench',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Text(
                                'Esc',
                                style: settingsOverviewText(theme)
                                    .copyWith(color: theme.text.muted),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                VerticalDivider(width: space.hairline),
              ],
              Expanded(
                key: const ValueKey('settings-content'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: settingsContentInset,
                    vertical: settingsContentVertical,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (widget.windowsCaption case final caption?
                              when narrow)
                            ListenableBuilder(
                              listenable: caption,
                              builder: (_, _) => caption.metrics == null
                                  ? _sectionMenu()
                                  : const SizedBox.shrink(),
                            )
                          else if (narrow &&
                              defaultTargetPlatform == TargetPlatform.windows)
                            _sectionMenu(),
                          Expanded(
                            child: editor == null
                                ? Text(
                                    'Agents',
                                    key: const Key('settings-content-heading'),
                                    style: _heading(
                                      theme,
                                      settingsContentHeadingSize,
                                    ),
                                  )
                                : Row(
                                    key: const Key('settings-content-heading'),
                                    children: [
                                      TextButton(
                                        onPressed: () => _select('agents'),
                                        style: TextButton.styleFrom(
                                          minimumSize:
                                              settingsInlineButtonMinimumSize,
                                          padding: EdgeInsets.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          foregroundColor: theme.text.muted,
                                          textStyle: theme
                                              .typography
                                              .material
                                              .labelMedium,
                                        ),
                                        child: const Text('Agents ›'),
                                      ),
                                      SizedBox(width: space.xs),
                                      Flexible(
                                        child: Text(
                                          editor,
                                          style: theme
                                              .typography
                                              .material
                                              .labelMedium,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          OutlinedButton.icon(
                            key: const Key('close-settings'),
                            onPressed: requestClose,
                            icon: const Icon(
                              Icons.close,
                              size: settingsCaptionGlyphSize,
                            ),
                            label: const Text('Close'),
                            style: OutlinedButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              minimumSize: settingsInlineButtonMinimumSize,
                              visualDensity: VisualDensity.standard,
                              padding: const EdgeInsets.symmetric(
                                horizontal: settingsInlineButtonInset,
                              ),
                              textStyle: theme.typography.material.labelMedium,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: space.inline),
                      Expanded(child: content),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (widget.recovery case final recovery?)
          ListenableBuilder(
            listenable: recovery,
            builder: (context, _) => _status(context, short),
          )
        else
          _status(context, short),
      ],
    );
  }

  TextStyle _heading(KumikoTheme theme, double size) => theme
      .typography
      .material
      .titleMedium!
      .copyWith(fontFamily: theme.typography.displayFamily, fontSize: size);

  Widget _sectionRow(KumikoTheme theme, SettingsSection section) {
    final selected = section.id == _selected;
    return Semantics(
      selected: selected,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? theme.surfaces.selected : null,
          borderRadius: BorderRadius.circular(theme.radius.small),
        ),
        child: Stack(
          children: [
            if (selected)
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: theme.spacing.tight,
                child: ColoredBox(color: theme.accent),
              ),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                key: Key('settings-section-${section.id}'),
                onPressed: () => _select(section.id),
                style: TextButton.styleFrom(
                  alignment: AlignmentDirectional.centerStart,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: settingsSectionMinimumSize,
                  visualDensity: VisualDensity.standard,
                  padding: EdgeInsets.symmetric(
                    horizontal: theme.spacing.rowInset,
                  ),
                  foregroundColor: theme.text.primary,
                ),
                child: Text(section.label),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionMenu() => PopupMenuButton<String>(
    key: const Key('settings-section-menu'),
    tooltip: 'Settings sections',
    icon: const Icon(Icons.menu),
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
  );

  Widget _status(BuildContext context, bool short) {
    final theme = KumikoTheme.of(context);
    final hello = widget.controller.hello;
    final cleanup = widget.cleanupAction?.call();
    final restart = widget.restartHost;
    if (hello == null || cleanup != null) {
      return Padding(
        key: const Key('settings-recovery'),
        padding: EdgeInsets.symmetric(horizontal: theme.spacing.inline),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: theme.spacing.inline,
          children: [
            if (hello == null) const Text('Host disconnected'),
            if (restart != null)
              TextButton(onPressed: restart, child: const Text('Restart host')),
            ?cleanup,
          ],
        ),
      );
    }
    if (short) return const SizedBox.shrink();
    return Container(
      key: const Key('settings-host-footer'),
      height: LayoutGeometry.settingsFooter,
      padding: const EdgeInsets.symmetric(horizontal: settingsFooterInset),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: theme.edges.subtle)),
      ),
      child: DefaultTextStyle(
        style: theme.typography.material.labelSmall!.copyWith(
          color: theme.text.muted,
        ),
        child: Row(
          children: [
            Icon(
              Icons.circle,
              size: theme.spacing.sm,
              color: theme.status.ok.foreground,
            ),
            const SizedBox(width: settingsFooterGap),
            const Text('Host connected'),
            const SizedBox(width: settingsFooterGap),
            Flexible(
              child: Text(
                'Protocol version ${hello.version}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
