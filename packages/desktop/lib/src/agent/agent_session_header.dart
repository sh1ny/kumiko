import 'dart:math' show max, min;

import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:host_protocol/host_protocol.dart';
import 'package:material_ui/material_ui.dart';

import '../layout_geometry.dart';
import '../theme/kumiko_theme.dart';
import 'agent_controller.dart';

/// The runtime's name as a chat shows it.
String agentRuntimeName(String runtimeKind) => switch (runtimeKind) {
  'codex' => 'Codex',
  'omp' => 'OMP',
  _ => 'Claude Code',
};

/// The small mark that stands for a runtime in the header and above its
/// blocks.
class AgentRuntimeMark extends StatelessWidget {
  const AgentRuntimeMark(this.runtimeKind, {super.key});

  final String runtimeKind;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final background = switch (runtimeKind) {
      'codex' => theme.text.secondary,
      'omp' => theme.status.ok.foreground,
      _ => theme.accent,
    };
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: theme.spacing.icon,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(theme.radius.small),
          ),
          child: Center(
            child: Text(
              agentRuntimeName(runtimeKind).substring(0, 1),
              style: theme.typography.agent.name.copyWith(
                color: theme.text.onAccent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One status in the header's details line; [warning] marks a state that
/// needs action (design D14).
class AgentDetailItem extends StatelessWidget {
  const AgentDetailItem(this.text, {super.key, this.warning = false});

  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    return Text(
      text,
      style: theme.typography.agent.detail.copyWith(
        color: warning ? theme.status.warning.foreground : theme.text.muted,
      ),
    );
  }
}

/// The header's short statuses: version, Kumiko tools, delegated summary,
/// and load and resume when either is unavailable.
List<AgentDetailItem> agentDetailItems(AgentLink link) {
  final adapter = link.adapter;
  final tools = link.toolsLabel == null ? null : link.tools;
  final load = link.capabilities.contains('load');
  final resume = link.capabilities.contains('resume');
  return [
    if (adapter != null) AgentDetailItem('${adapter.name} ${adapter.version}'),
    if (tools != null)
      switch (tools.status) {
        AgentToolsStatus.notYetUsed => const AgentDetailItem(
          'Tools not yet used',
        ),
        AgentToolsStatus.connected => const AgentDetailItem('Tools connected'),
        AgentToolsStatus.notStarted => const AgentDetailItem(
          'Tools not started by the adapter',
        ),
        _ => const AgentDetailItem('Tools unavailable', warning: true),
      },
    for (final (text, warning)
        in link.delegatedSummary ?? const <(String, bool)>[])
      AgentDetailItem(text, warning: warning),
    if (adapter != null && !(load && resume))
      AgentDetailItem(switch ((load, resume)) {
        (true, _) => 'No resume in ${adapter.version}',
        (_, true) => 'No load in ${adapter.version}',
        _ => 'No load or resume in ${adapter.version}',
      }),
  ];
}

/// The full status lines behind the details button, as the pane showed
/// them before the header row.
List<String> agentDetailLines(AgentLink link) {
  final adapter = link.adapter;
  String capability(String name) => link.capabilities.contains(name)
      ? 'available'
      : 'unavailable for ${adapter!.version}';
  return [
    if (adapter != null) '${adapter.name} ${adapter.version}',
    ?link.toolsLabel,
    ?link.delegatedLabel,
    if (adapter != null)
      'Load: ${capability('load')} · Resume: ${capability('resume')}'
          '${link.runtimeKind != 'claude-code' ? '' : ' · Settings: ${link.capabilities.contains('settings')
                    ? 'available'
                    : link.waitingForSettings
                    ? 'checking'
                    : capability('settings')}'}',
    if (link.runtimeKind == 'omp')
      'The approval mode Kumiko chose for this session decides when OMP '
          'asks. Kumiko only answers supported one-shot approvals and does '
          'not sandbox OMP.',
  ];
}

/// The pane header: runtime mark, title, state, details line and the
/// details button, in one row (design D14). The title truncates first; when
/// the details do not fit beside it they wrap onto further lines below, and
/// no status is cut.
class AgentSessionHeader extends StatelessWidget {
  const AgentSessionHeader({
    super.key,
    required this.link,
    required this.title,
    required this.state,
  });

  final AgentLink link;
  final String title;
  final Widget state;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    final id = link.paneId;
    final items = agentDetailItems(link);
    final scaler = MediaQuery.textScalerOf(context);
    final titleStyle = theme.typography.agent.title.copyWith(
      color: theme.text.primary,
    );
    final detailStyle = theme.typography.agent.detail;
    final details = Wrap(
      key: Key('agent-details-$id'),
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: space.xs,
      runSpacing: space.tight,
      children: [
        for (final (i, item) in items.indexed) ...[
          if (i > 0)
            Text('·', style: detailStyle.copyWith(color: theme.text.muted)),
          item,
        ],
      ],
    );
    final titleText = Text(
      title,
      key: Key('agent-title-$id'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: titleStyle,
    );
    final button = AgentDetailsButton(link: link);
    return LayoutBuilder(
      builder: (context, box) {
        double width(String text, TextStyle style) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final measured = painter.width;
          painter.dispose();
          return measured;
        }

        // The details stay beside the title while the title keeps up to
        // half the row; past that they move below it.
        final detailsWidth =
            width(items.map((i) => i.text).join(' · '), detailStyle) +
            items.length * space.xs * 2;
        final fixed =
            space.icon * 3 +
            space.inline * 4 +
            width(link.statusLabel, detailStyle) +
            space.xxl;
        final titleShare = width(title, titleStyle).clamp(0, box.maxWidth / 2);
        // In a pane too narrow for the chip beside a readable title, the
        // chip leads the second line; it is never cut.
        final chipBeside = fixed + space.xxl * 2 <= box.maxWidth;
        final oneLine =
            chipBeside &&
            (items.isEmpty ||
                titleShare + fixed + detailsWidth <= box.maxWidth);
        // The title and chip share one flexible group, so the button keeps
        // the row's end and the title truncates before anything else.
        final top = Row(
          children: [
            AgentRuntimeMark(link.runtimeKind),
            SizedBox(width: space.inline),
            Expanded(
              child: Row(
                children: [
                  Flexible(child: titleText),
                  if (chipBeside) ...[SizedBox(width: space.inline), state],
                ],
              ),
            ),
            if (oneLine && items.isNotEmpty) ...[
              SizedBox(width: space.inline),
              Expanded(child: details),
            ],
            SizedBox(width: space.xs),
            button,
          ],
        );
        if (oneLine) return top;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: space.xs,
          children: [
            top,
            if (chipBeside)
              Align(alignment: AlignmentDirectional.centerEnd, child: details)
            else
              Wrap(
                spacing: space.inline,
                runSpacing: space.tight,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [state, if (items.isNotEmpty) details],
              ),
          ],
        );
      },
    );
  }
}

/// The details button: hover or focus shows the full status, click or
/// Enter pins it, and Escape or a click elsewhere closes it while focus
/// stays on the button.
class AgentDetailsButton extends StatefulWidget {
  const AgentDetailsButton({super.key, required this.link});

  final AgentLink link;

  @override
  State<AgentDetailsButton> createState() => _AgentDetailsButtonState();
}

class _AgentDetailsButtonState extends State<AgentDetailsButton> {
  final _portal = OverlayPortalController();
  final _focus = FocusNode(debugLabel: 'Session details');
  final _region = Object();
  bool _hover = false, _pinned = false, _shut = false;

  bool get _shown => !_shut && (_pinned || _hover || _focus.hasFocus);

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
    HardwareKeyboard.instance.addHandler(_escapeElsewhere);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_escapeElsewhere);
    _focus
      ..removeListener(_focusChanged)
      ..dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (!_focus.hasFocus) {
      _pinned = false;
      _shut = false;
    }
    _sync();
  }

  /// Escape closes a panel the pointer opened while focus is elsewhere,
  /// such as in the composer, and leaves that focus where it is. The panel
  /// shows again once the pointer leaves the button and comes back.
  bool _escapeElsewhere(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !_shown ||
        _focus.hasFocus) {
      return false;
    }
    _pinned = false;
    _shut = true;
    _sync();
    return true;
  }

  void _sync() {
    if (!mounted) return;
    setState(() {});
    if (_shown) {
      _portal.show();
    } else {
      _portal.hide();
    }
  }

  /// Click or Enter pins the panel open, or closes a pinned one.
  void _activate() {
    _pinned = !(_pinned && _shown);
    _shut = !_pinned;
    _sync();
  }

  void _close() {
    _pinned = false;
    _shut = true;
    _sync();
  }

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final lines = agentDetailLines(widget.link);
    final id = widget.link.paneId;
    return TapRegion(
      groupId: _region,
      // A click elsewhere closes the panel however it opened; if the
      // button keeps focus, the panel stays shut until focus returns.
      onTapOutside: (_) {
        if (!_shown) return;
        if (_focus.hasFocus) {
          _close();
        } else {
          _pinned = false;
          _sync();
        }
      },
      // The panel opens below the button, or above it when there is more
      // room there, and shifts sideways to stay in the window; content
      // taller than the room scrolls.
      child: OverlayPortal.overlayChildLayoutBuilder(
        controller: _portal,
        overlayChildBuilder: (context, info) => CustomSingleChildLayout(
          delegate: _PanelPlacement(
            anchor: MatrixUtils.transformRect(
              info.childPaintTransform,
              Offset.zero & info.childSize,
            ),
            gap: theme.spacing.rowInset,
            margin: theme.spacing.md,
          ),
          child: TapRegion(groupId: _region, child: _panel(theme, lines, id)),
        ),
        child: MouseRegion(
          onEnter: (_) {
            _hover = true;
            _sync();
          },
          onExit: (_) {
            _hover = false;
            if (!_focus.hasFocus) _shut = false;
            _sync();
          },
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.escape &&
                  _shown) {
                _close();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: Semantics(
              hint: lines.join('\n'),
              child: IconButton(
                key: Key('agent-details-button-$id'),
                focusNode: _focus,
                onPressed: _activate,
                iconSize: theme.spacing.icon,
                color: _shown ? theme.text.primary : theme.text.muted,
                icon: const Icon(
                  Icons.info_outline,
                  semanticLabel: 'Session details',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(KumikoTheme theme, List<String> lines, String id) {
    final style = theme.typography.agent.detail.copyWith(
      color: theme.text.secondary,
    );
    return ConstrainedBox(
      key: Key('agent-details-panel-$id'),
      constraints: const BoxConstraints(
        maxWidth: LayoutGeometry.agentDetailsWidth,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.surfaces.raised,
            border: Border.all(
              color: theme.edges.strong,
              width: theme.spacing.hairline,
            ),
            borderRadius: BorderRadius.circular(theme.radius.medium),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: theme.spacing.md,
              vertical: theme.spacing.inline,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: theme.spacing.xs,
              children: [for (final line in lines) Text(line, style: style)],
            ),
          ),
        ),
      ),
    );
  }
}

/// Places the details panel by its button ([anchor], in the overlay's
/// coordinates): below it when it fits, otherwise on the side with more
/// room, its right edge on the button's where the window allows, and never
/// closer than [margin] to the overlay's edges.
class _PanelPlacement extends SingleChildLayoutDelegate {
  const _PanelPlacement({
    required this.anchor,
    required this.gap,
    required this.margin,
  });

  final Rect anchor;
  final double gap;
  final double margin;

  double _below(Size size) => size.height - anchor.bottom - gap - margin;
  double _above() => anchor.top - gap - margin;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    return BoxConstraints(
      maxWidth: max(0, size.width - 2 * margin),
      maxHeight: max(0, max(_below(size), _above())),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final below = childSize.height <= _below(size) || _below(size) >= _above();
    final top = below
        ? anchor.bottom + gap
        : anchor.top - gap - childSize.height;
    final right = size.width - margin - childSize.width;
    final left = min(max(anchor.right - childSize.width, margin), right);
    return Offset(max(left, margin), top);
  }

  @override
  bool shouldRelayout(_PanelPlacement old) =>
      anchor != old.anchor || gap != old.gap || margin != old.margin;
}
