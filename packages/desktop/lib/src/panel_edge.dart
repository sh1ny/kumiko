import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/services.dart';

import 'layout_geometry.dart';
import 'theme/kumiko_theme.dart';

/// The resize edge of a side panel: a 6 px target inside the panel, next to
/// the centre (ADR 0023).
///
/// The edge owns no width. A drag reports the width the pointer asks for,
/// and keys report the width they step to; the page clamps both and decides
/// what is saved. Place it as the last child of the panel's `Stack`, so Tab
/// reaches it after the panel's controls.
class PanelEdge extends StatefulWidget {
  const PanelEdge({
    super.key,
    required this.side,
    required this.width,
    required this.max,
    required this.pastCollapse,
    required this.releaseLabel,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
    required this.onWidth,
    required this.onReset,
  });

  final PanelSide side;

  /// The width the panel shows.
  final double width;

  /// The widest this edge can go now.
  final double max;

  /// A release now would collapse the panel.
  final bool pastCollapse;

  /// What the tip says past the collapse point, such as
  /// 'Release to collapse Projects'.
  final String releaseLabel;

  /// Starts a drag; returns its id, which the other drag calls carry.
  final int Function() onDragStart;
  final void Function(int id, double asked) onDragUpdate;

  /// The drag ended with the pointer asking for [asked].
  final void Function(int id, double asked) onDragEnd;
  final void Function(int id) onDragCancel;

  /// A key asks for [width]; the page clamps and saves it.
  final ValueChanged<double> onWidth;

  /// Double-click or Enter: back to the window-size default. Returns the
  /// width the edge shows after it, so a key before the next build steps
  /// from there.
  final double Function() onReset;

  @override
  State<PanelEdge> createState() => _PanelEdgeState();
}

class _PanelEdgeState extends State<PanelEdge> {
  final _focus = FocusNode(debugLabel: 'panel edge');
  bool _hovered = false;
  int? _drag;
  double _startWidth = 0;
  double _startX = 0;
  FocusNode? _before;
  final _tip = OverlayPortalController(debugLabel: 'panel edge tip');

  /// Where the pointer holds the edge, from its top; the tip sits beside
  /// it. Null when the keyboard has the edge: the tip then sits mid-edge.
  double? _pointerY;

  /// The width the last key asked for, until the page shows a new width:
  /// keys that arrive before the next frame step on from it.
  double? _asked;

  PanelSide get side => widget.side;
  String get _name => side == PanelSide.sidebar ? 'Projects' : 'Sessions';

  /// Sessions sits right of the centre, so it grows to the left.
  double get _grow => side == PanelSide.sidebar ? 1 : -1;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
  }

  @override
  void dispose() {
    // An edge removed mid-drag gives focus back to where the drag took it
    // from; a floating panel's close then moves it on after the frame.
    final before = _before;
    if (_drag != null &&
        before != null &&
        before.context != null &&
        before.canRequestFocus) {
      before.requestFocus();
    }
    _focus
      ..removeListener(_focusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(PanelEdge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.width != oldWidget.width || widget.max != oldWidget.max) {
      _asked = null;
    }
  }

  void _focusChanged() {
    _showTip();
    setState(() {});
  }

  /// The tip shows while a drag is on or the edge has focus.
  void _showTip() {
    if (_drag != null || _focus.hasFocus) {
      _tip.show();
    } else {
      _tip.hide();
    }
  }

  void _reset() => _asked = widget.onReset();

  /// Asks for [width] within the limits. A step that cannot move the edge
  /// saves nothing, so a width the window squeezed stays saved.
  void _ask(double width) {
    final asked = width.clamp(PanelLimits.min(side), widget.max);
    if (asked == (_asked ?? widget.width)) return;
    _asked = asked;
    widget.onWidth(asked);
  }

  void _start(DragStartDetails details) {
    _before = FocusManager.instance.primaryFocus;
    _focus.requestFocus();
    setState(() {
      _drag = widget.onDragStart();
      _startWidth = widget.width;
      _startX = details.globalPosition.dx;
      _pointerY = details.localPosition.dy;
    });
    _showTip();
  }

  double _askedAt(double x) => _startWidth + _grow * (x - _startX);

  void _update(DragUpdateDetails details) {
    final id = _drag;
    if (id == null) return;
    widget.onDragUpdate(id, _askedAt(details.globalPosition.dx));
    setState(() => _pointerY = details.localPosition.dy);
  }

  void _finish(void Function(int id) report) {
    final id = _drag;
    if (id == null) return;
    setState(() {
      _drag = null;
      _pointerY = null;
    });
    _showTip();
    report(id);
    final before = _before;
    _before = null;
    if (before != null && before.context != null && before.canRequestFocus) {
      before.requestFocus();
    }
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      // During a drag Escape cancels only the drag (design D8).
      if (_drag == null) return KeyEventResult.ignored;
      _finish(widget.onDragCancel);
      return KeyEventResult.handled;
    }
    // Other keys, Tab included, wait for the drag: focus stays on the edge
    // so Escape can still cancel it.
    if (_drag != null) return KeyEventResult.handled;
    final step = PanelLimits.step;
    final from = _asked ?? widget.width;
    final width = switch (key) {
      LogicalKeyboardKey.arrowRight => from + _grow * step,
      LogicalKeyboardKey.arrowLeft => from - _grow * step,
      LogicalKeyboardKey.home => PanelLimits.min(side),
      LogicalKeyboardKey.end => widget.max,
      _ => null,
    };
    if (width != null) {
      _ask(width);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _reset();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    final active = _hovered || _drag != null || _focus.hasFocus;
    final colour = widget.pastCollapse && _drag != null
        ? theme.status.error.foreground
        : theme.accent;
    final step = PanelLimits.step;
    final min = PanelLimits.min(side);
    String px(double width) => '${width.round()} px';
    return Semantics(
      slider: true,
      label: 'Resize $_name',
      value: px(widget.width),
      increasedValue: px((widget.width + step).clamp(min, widget.max)),
      decreasedValue: px((widget.width - step).clamp(min, widget.max)),
      onIncrease: () => _ask((_asked ?? widget.width) + step),
      onDecrease: () => _ask((_asked ?? widget.width) - step),
      child: Focus(
        focusNode: _focus,
        onKeyEvent: _key,
        child: keepsTextFocus(
          child: MouseRegion(
            key: Key('${side.name}-edge'),
            cursor: SystemMouseCursors.resizeColumn,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            // A cancelled pointer cancels the drag before the recogniser can
            // report it as ended, which would save it.
            child: Listener(
              onPointerCancel: (_) => _finish(widget.onDragCancel),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                dragStartBehavior: DragStartBehavior.down,
                onHorizontalDragStart: _start,
                onHorizontalDragUpdate: _update,
                onHorizontalDragEnd: (details) {
                  final asked = _askedAt(details.globalPosition.dx);
                  _finish((id) => widget.onDragEnd(id, asked));
                },
                onHorizontalDragCancel: () => _finish(widget.onDragCancel),
                onDoubleTap: _reset,
                child: OverlayPortal.overlayChildLayoutBuilder(
                  controller: _tip,
                  overlayChildBuilder: _tipBox,
                  child: SizedBox(
                    width: LayoutGeometry.splitDragTarget,
                    child: active
                        ? Align(
                            alignment: side == PanelSide.sidebar
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Stack(
                              key: Key('${side.name}-edge-line'),
                              alignment: Alignment.center,
                              clipBehavior: Clip.none,
                              children: [
                                SizedBox(
                                  width: space.tight,
                                  height: double.infinity,
                                  child: ColoredBox(color: colour),
                                ),
                                Container(
                                  width: space.xs,
                                  height: space.xxl,
                                  decoration: BoxDecoration(
                                    color: colour,
                                    borderRadius: BorderRadius.circular(
                                      space.tight,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The live width beside the pointer, with the window maximum when the
  /// edge has reached it; past the collapse point, what a release does;
  /// on a focused edge, its width and keys.
  Widget _tipBox(BuildContext context, OverlayChildLayoutInfo info) {
    final theme = KumikoTheme.of(context);
    final space = theme.spacing;
    final past = widget.pastCollapse && _drag != null;
    final width = '${widget.width.round()} px';
    final (String text, String? note) = past
        ? (widget.releaseLabel, null)
        : _drag != null
        ? (width, widget.width >= widget.max ? 'max for this window' : null)
        : (
            width,
            '← → ${PanelLimits.step.round()} px · Home End · Enter resets',
          );
    final ink = past ? theme.status.error.foreground : theme.text.primary;
    final edge = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    return CustomSingleChildLayout(
      delegate: _TipPlacement(
        edge: edge,
        y: edge.top + (_pointerY ?? info.childSize.height / 2),
        right: side == PanelSide.sidebar,
        gap: space.sm,
      ),
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Material(
            key: Key('${side.name}-edge-tip'),
            color: theme.surfaces.raised,
            elevation: space.sm,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: past ? ink : theme.edges.strong),
              borderRadius: BorderRadius.circular(theme.radius.small),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: space.sm,
                vertical: space.xs,
              ),
              child: Text.rich(
                TextSpan(
                  text: text,
                  style: theme.typography.mono.copyWith(color: ink),
                  children: [
                    if (note != null) ...[
                      const TextSpan(text: '  '),
                      TextSpan(
                        text: note,
                        style: theme.typography.material.bodySmall?.copyWith(
                          color: theme.text.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws [edge] over the inner side of [panel] (its right side when
/// [right]) and puts it after every control of the panel in Tab order,
/// wherever reading order would place it.
Widget panelWithEdge({
  required Widget panel,
  required Widget edge,
  required bool right,
}) => FocusTraversalGroup(
  policy: OrderedTraversalPolicy(),
  child: Stack(
    fit: StackFit.expand,
    children: [
      FocusTraversalOrder(
        order: const NumericFocusOrder(0),
        child: FocusTraversalGroup(child: panel),
      ),
      Positioned(
        top: 0,
        bottom: 0,
        left: right ? null : 0,
        right: right ? 0 : null,
        child: FocusTraversalOrder(
          order: const NumericFocusOrder(1),
          child: edge,
        ),
      ),
    ],
  ),
);

/// Puts the tip beside the edge, toward the centre when it fits there,
/// else on the panel side, and always inside the window.
class _TipPlacement extends SingleChildLayoutDelegate {
  _TipPlacement({
    required this.edge,
    required this.y,
    required this.right,
    required this.gap,
  });

  final Rect edge;
  final double y;
  final bool right;
  final double gap;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size child) {
    final after = edge.right + gap;
    final before = edge.left - gap - child.width;
    bool fits(double x) => x >= 0 && x + child.width <= size.width;
    final (first, second) = right ? (after, before) : (before, after);
    final x = fits(first)
        ? first
        : fits(second)
        ? second
        : first.clamp(0.0, math.max(0.0, size.width - child.width)).toDouble();
    final double top = (y - child.height / 2).clamp(
      0.0,
      math.max(0.0, size.height - child.height),
    );
    return Offset(x, top);
  }

  @override
  bool shouldRelayout(_TipPlacement old) =>
      edge != old.edge || y != old.y || right != old.right || gap != old.gap;
}

/// Puts [child] inside the tap region of every text field in the default
/// group, so pressing it does not take focus from the field the user was
/// typing in, such as a chat composer. Every pointer target of the side
/// panels goes through it; what the target then does decides where focus
/// goes (D7, D8).
Widget keepsTextFocus({bool enabled = true, required Widget child}) =>
    TapRegion(groupId: EditableText, enabled: enabled, child: child);
