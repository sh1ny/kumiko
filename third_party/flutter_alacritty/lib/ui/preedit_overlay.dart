import 'package:flutter/widgets.dart';

class TerminalPreeditStyle {
  const TerminalPreeditStyle({
    required this.background,
    required this.foreground,
    required this.underline,
    required this.padding,
    required this.radius,
    required this.gap,
  });

  final Color background;
  final Color foreground;
  final bool underline;
  final EdgeInsets padding;
  final BorderRadius radius;
  final double gap;
}

/// Floating preedit (composing) string drawn just below the cursor cell.
///
/// The OS IM (fcitx / IBus / etc.) draws its OWN candidate window adjacent to
/// the cursor — we only render the active preedit substring. Callers should
/// gate construction so this widget is only mounted while [text] is non-empty.
class PreeditOverlay extends StatelessWidget {
  const PreeditOverlay({
    required this.text,
    required this.cursorRect,
    required this.chrome,
    required this.textStyle,
    super.key,
  });

  /// The composing substring (`composing.textInside(value.text)` from ImeSession).
  final String text;

  /// Local coordinates of the cursor cell. The overlay floats below it.
  final Rect cursorRect;
  final TerminalPreeditStyle chrome;
  final TextStyle textStyle;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: cursorRect.left,
      top: cursorRect.bottom + chrome.gap,
      child: IgnorePointer(
        child: Container(
          padding: chrome.padding,
          decoration: BoxDecoration(
            color: chrome.background,
            borderRadius: chrome.radius,
          ),
          child: Text(
            text,
            style: textStyle.copyWith(
              color: chrome.foreground,
              decoration: chrome.underline
                  ? TextDecoration.underline
                  : TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }
}
