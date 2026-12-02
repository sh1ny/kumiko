import 'package:material_ui/material_ui.dart';

import 'kumiko_theme.dart';

/// The two diagonal families are decorative. Keep their ink behind the
/// content and out of its repaint path.
class ThemeOrnament extends StatelessWidget {
  const ThemeOrnament({
    super.key,
    required this.background,
    required this.child,
  });

  final Color background;
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: background,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _Lattice(KumikoTheme.of(context).ornament),
              ),
            ),
          ),
        ),
        child,
      ],
    ),
  );
}

class _Lattice extends CustomPainter {
  const _Lattice(this.tokens);

  final OrnamentTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = tokens.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = tokens.stroke;
    final rising = Path();
    final falling = Path();
    for (var x = -size.height; x < size.width; x += tokens.pitch) {
      rising
        ..moveTo(x, size.height)
        ..lineTo(x + size.height, 0);
      falling
        ..moveTo(x, 0)
        ..lineTo(x + size.height, size.height);
    }
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawPath(rising, paint);
    canvas.drawPath(falling, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Lattice oldDelegate) => oldDelegate.tokens != tokens;
}
