import 'package:material_ui/material_ui.dart';

/// The Zynk mark: a rounded tile with a gradient and a "Z" made of two
/// synced arcs. Follows the active palette.
class ZynkLogo extends StatelessWidget {
  const ZynkLogo({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Zynk',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.28),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [scheme.primary, scheme.tertiary],
          ),
          boxShadow: [
            BoxShadow(
              color: scheme.primary.withValues(alpha: 0.2),
              blurRadius: size * 0.25,
              offset: Offset(0, size * 0.06),
            ),
          ],
        ),
        child: CustomPaint(painter: _ZPainter(scheme.onPrimary)),
      ),
    );
  }
}

class _ZPainter extends CustomPainter {
  const _ZPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.11
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(s * 0.3, s * 0.3)
      ..lineTo(s * 0.7, s * 0.3)
      ..lineTo(s * 0.3, s * 0.7)
      ..lineTo(s * 0.7, s * 0.7);
    canvas.drawPath(path, paint);
    canvas.drawCircle(
      Offset(s * 0.7, s * 0.7),
      s * 0.075,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_ZPainter old) => old.color != color;
}
