import 'package:material_ui/material_ui.dart';

import 'kumiko_theme.dart';

/// Adds a focus edge to a control that already participates in traversal.
/// The builder passes the node to that control, not to an extra focus target.
class FocusOutline extends StatefulWidget {
  const FocusOutline({super.key, required this.builder});

  final Widget Function(FocusNode) builder;

  @override
  State<FocusOutline> createState() => _FocusOutlineState();
}

class _FocusOutlineState extends State<FocusOutline> {
  final _node = FocusNode();

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FocusEdge(node: _node, child: widget.builder(_node));
}

/// Paints a focus edge for an existing node without rebuilding its contents.
class FocusEdge extends StatelessWidget {
  const FocusEdge({super.key, required this.node, required this.child});

  final FocusNode node;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    return ListenableBuilder(
      listenable: node,
      child: child,
      builder: (context, child) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: _focusDecoration(theme, node.hasPrimaryFocus),
        child: child,
      ),
    );
  }
}

/// Paints a keyboard edge around the menu label without changing Material's
/// menu route or adding a focus target.
class ThemedPopupMenuItem<T> extends PopupMenuItem<T> {
  const ThemedPopupMenuItem({
    super.key,
    super.value,
    super.enabled,
    required super.child,
  });

  @override
  PopupMenuItemState<T, ThemedPopupMenuItem<T>> createState() =>
      _ThemedPopupMenuItemState<T>();
}

class _ThemedPopupMenuItemState<T>
    extends PopupMenuItemState<T, ThemedPopupMenuItem<T>> {
  @override
  Widget buildChild() => _MenuFocus(child: super.buildChild());
}

class _MenuFocus extends StatelessWidget {
  const _MenuFocus({required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: _focusDecoration(
      KumikoTheme.of(context),
      Focus.of(context).hasPrimaryFocus,
      strokeAlign: BorderSide.strokeAlignOutside,
    ),
    child: child,
  );
}

BoxDecoration _focusDecoration(
  KumikoTheme theme,
  bool focused, {
  double strokeAlign = BorderSide.strokeAlignInside,
}) => BoxDecoration(
  borderRadius: BorderRadius.circular(theme.radius.small),
  border: focused
      ? Border.all(
          color: theme.edges.focus,
          width: theme.spacing.tight,
          strokeAlign: strokeAlign,
        )
      : null,
);
