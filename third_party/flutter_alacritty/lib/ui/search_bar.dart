import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Paint and spacing for the host's terminal search chrome.
class TerminalSearchBarStyle {
  const TerminalSearchBarStyle({
    required this.background,
    required this.icon,
    required this.invalid,
    required this.text,
    required this.hint,
    required this.cursor,
    required this.field,
    required this.buttons,
    required this.tooltip,
    required this.padding,
    required this.leadingSize,
    required this.iconSize,
    required this.toggleExtent,
    required this.gap,
  });

  final Color background;
  final Color icon;
  final Color invalid;
  final TextStyle text;
  final TextStyle hint;
  final Color cursor;
  final InputDecoration field;
  final ButtonStyle buttons;
  final TooltipThemeData tooltip;
  final EdgeInsets padding;
  final double leadingSize;
  final double iconSize;
  final double toggleExtent;
  final double gap;
}

/// Bottom search bar: a text field plus prev/next/close and option toggles.
/// Pure UI — all terminal logic stays in the host (e.g. `ExampleTerminalApp`)
/// via the callbacks.
class TerminalSearchBar extends StatefulWidget {
  const TerminalSearchBar({
    required this.chrome,
    required this.visible,
    required this.onChanged,
    required this.onNext,
    required this.onPrev,
    required this.onClose,
    this.invalidPattern = false,
    this.caseSensitive = false,
    this.wholeWord = false,
    this.regex = true,
    this.wrap = true,
    this.onCaseSensitiveChanged,
    this.onWholeWordChanged,
    this.onRegexChanged,
    this.onWrapChanged,
    super.key,
  });

  final TerminalSearchBarStyle chrome;

  /// Controls focus + text clearing on open/close. The widget is meant to be
  /// kept mounted (under Offstage) so first-time costs (IME attach, Material
  /// icon font load) are paid at app startup, not on first search open.
  final bool visible;
  final bool invalidPattern;
  final ValueChanged<String> onChanged;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final VoidCallback onClose;

  /// Defaults match [TerminalSearchOptions] / GNOME-aligned engine defaults.
  final bool caseSensitive;
  final bool wholeWord;
  final bool regex;
  final bool wrap;

  final ValueChanged<bool>? onCaseSensitiveChanged;
  final ValueChanged<bool>? onWholeWordChanged;
  final ValueChanged<bool>? onRegexChanged;
  final ValueChanged<bool>? onWrapChanged;

  @override
  State<TerminalSearchBar> createState() => _TerminalSearchBarState();
}

class _TerminalSearchBarState extends State<TerminalSearchBar> {
  late final FocusNode _node = FocusNode(onKeyEvent: _onKey);
  final TextEditingController _ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.visible) _node.requestFocus();
  }

  @override
  void didUpdateWidget(TerminalSearchBar old) {
    super.didUpdateWidget(old);
    if (widget.visible == old.visible) return;
    if (widget.visible) {
      _node.requestFocus();
    } else {
      _node.unfocus();
      _ctrl.clear(); // reset pattern so reopening doesn't re-arm a stale search
    }
  }

  @override
  void dispose() {
    _node.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent)
      return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.escape) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.enter ||
        e.logicalKey == LogicalKeyboardKey.numpadEnter) {
      HardwareKeyboard.instance.isShiftPressed
          ? widget.onPrev()
          : widget.onNext();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _toggle({
    required String tooltip,
    required IconData icon,
    required bool selected,
    required ValueChanged<bool>? onChanged,
  }) {
    final style = widget.chrome;
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: style.iconSize),
      style: style.buttons,
      isSelected: selected,
      onPressed: onChanged == null ? null : () => onChanged(!selected),
      visualDensity: VisualDensity.compact,
      constraints: BoxConstraints(
        minWidth: style.toggleExtent,
        minHeight: style.toggleExtent,
      ),
      padding: EdgeInsets.zero,
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.chrome;
    return TooltipTheme(
      data: style.tooltip,
      child: Container(
        color: style.background,
        padding: style.padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  widget.invalidPattern ? Icons.error_outline : Icons.search,
                  size: style.leadingSize,
                  color: widget.invalidPattern ? style.invalid : style.icon,
                ),
                SizedBox(width: style.gap),
                Expanded(
                  // Enter / Shift+Enter / Esc are handled by _node.onKeyEvent (set on
                  // the FocusNode itself), which fires BEFORE the TextField's text-
                  // input consumes the key — TextField was eating Shift+Enter as a
                  // newline-insertion attempt, so onPrev never fired. onSubmitted is
                  // gone too so Enter isn't double-handled.
                  child: TextField(
                    controller: _ctrl,
                    focusNode: _node,
                    style: style.text,
                    cursorColor: style.cursor,
                    decoration: style.field.copyWith(
                      hintText: widget.invalidPattern
                          ? 'invalid regex'
                          : (widget.regex ? 'search (regex)' : 'search'),
                      hintStyle: widget.invalidPattern
                          ? style.hint.copyWith(color: style.invalid)
                          : style.hint,
                    ),
                    onChanged: widget.onChanged,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.keyboard_arrow_up, size: style.iconSize),
                  style: style.buttons,
                  onPressed: widget.onPrev,
                ),
                IconButton(
                  icon: Icon(Icons.keyboard_arrow_down, size: style.iconSize),
                  style: style.buttons,
                  onPressed: widget.onNext,
                ),
                IconButton(
                  icon: Icon(Icons.close, size: style.iconSize),
                  style: style.buttons,
                  onPressed: widget.onClose,
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 0,
                runSpacing: 0,
                children: [
                  _toggle(
                    tooltip: 'Match case',
                    icon: Icons.format_size,
                    selected: widget.caseSensitive,
                    onChanged: widget.onCaseSensitiveChanged,
                  ),
                  _toggle(
                    tooltip: 'Whole word',
                    icon: Icons.text_fields,
                    selected: widget.wholeWord,
                    onChanged: widget.onWholeWordChanged,
                  ),
                  _toggle(
                    tooltip: 'Regex',
                    icon: Icons.code,
                    selected: widget.regex,
                    onChanged: widget.onRegexChanged,
                  ),
                  _toggle(
                    tooltip: 'Wrap',
                    icon: Icons.wrap_text,
                    selected: widget.wrap,
                    onChanged: widget.onWrapChanged,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
