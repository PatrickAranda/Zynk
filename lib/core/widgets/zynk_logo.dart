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

/// The Zynk mark being drawn: the "Z" traces itself like a pen while
/// ticking off three little "tasks" on its way (one per corner), then the
/// final dot lands. [progress] goes from 0 to 1.
class DrawnZynkLogo extends StatelessWidget {
  const DrawnZynkLogo({
    super.key,
    required this.progress,
    this.size = 96,
    this.checkColors = const [],
  });

  final double progress;
  final double size;

  /// Colours of the three checkpoints (defaults to the palette).
  final List<Color> checkColors;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tile = Curves.easeOutBack.transform(
      (progress / 0.22).clamp(0.0, 1.0),
    );
    return Semantics(
      label: 'Zynk',
      child: SizedBox(
        width: size * 1.5,
        height: size * 1.5,
        child: Center(
          child: Transform.scale(
            scale: 0.7 + 0.3 * tile,
            child: Opacity(
              opacity: (progress / 0.15).clamp(0.0, 1.0),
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
                      color: scheme.primary.withValues(alpha: 0.25),
                      blurRadius: size * 0.3,
                      offset: Offset(0, size * 0.06),
                    ),
                  ],
                ),
                child: CustomPaint(
                  painter: _DrawnZPainter(
                    progress: progress,
                    color: scheme.onPrimary,
                    checks: checkColors.length >= 3
                        ? checkColors
                        : [scheme.secondary, scheme.tertiary, scheme.primary],
                    background: scheme.surface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawnZPainter extends CustomPainter {
  const _DrawnZPainter({
    required this.progress,
    required this.color,
    required this.checks,
    required this.background,
  });

  final double progress;
  final Color color;
  final List<Color> checks;
  final Color background;

  // Timeline (0..1): stroke 0.18-0.72, dot 0.72-0.82.
  static const _drawFrom = 0.18;
  static const _drawTo = 0.72;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final corners = [
      Offset(s * 0.3, s * 0.3),
      Offset(s * 0.7, s * 0.3),
      Offset(s * 0.3, s * 0.7),
      Offset(s * 0.7, s * 0.7),
    ];
    final path = Path()..moveTo(corners[0].dx, corners[0].dy);
    for (final c in corners.skip(1)) {
      path.lineTo(c.dx, c.dy);
    }
    final metric = path.computeMetrics().first;
    final total = metric.length;
    final t = Curves.easeInOutCubic.transform(
      ((progress - _drawFrom) / (_drawTo - _drawFrom)).clamp(0.0, 1.0),
    );
    final drawn = total * t;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.11
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (drawn > 0) canvas.drawPath(metric.extractPath(0, drawn), stroke);

    // Pen tip with a soft glow while drawing.
    if (t > 0 && t < 1) {
      final tip = metric.getTangentForOffset(drawn)?.position;
      if (tip != null) {
        canvas.drawCircle(
          tip,
          s * 0.09,
          Paint()
            ..color = color.withValues(alpha: 0.35)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.04),
        );
      }
    }

    // Checkpoints: a task is ticked when the pen passes each corner.
    final seg1 = (corners[1] - corners[0]).distance;
    final seg2 = (corners[2] - corners[1]).distance;
    final stations = [seg1, seg1 + seg2, total];
    final outward = [
      Offset(s * 0.14, -s * 0.14),
      Offset(-s * 0.16, s * 0.12),
      Offset(s * 0.14, s * 0.14),
    ];
    for (var i = 0; i < 3; i++) {
      final reached = drawn - stations[i];
      if (reached < -total * 0.02) continue;
      final pop = Curves.easeOutBack.transform(
        (reached / (total * 0.18) + 0.1).clamp(0.0, 1.0),
      );
      final fade = i == 2
          ? (1 - ((progress - 0.8) / 0.12).clamp(0.0, 1.0))
          : (1 - ((progress - 0.74) / 0.12).clamp(0.0, 1.0));
      if (fade <= 0) continue;
      final center = corners[i + 1] + outward[i];
      _check(canvas, center, s * 0.09 * pop, checks[i], fade);
    }

    // Final dot.
    final dot = Curves.elasticOut.transform(
      ((progress - _drawTo) / 0.14).clamp(0.0, 1.0),
    );
    if (dot > 0) {
      canvas.drawCircle(corners[3], s * 0.075 * dot, Paint()..color = color);
    }
  }

  void _check(Canvas canvas, Offset c, double r, Color tint, double alpha) {
    if (r <= 0) return;
    canvas.drawCircle(
      c,
      r,
      Paint()..color = background.withValues(alpha: alpha),
    );
    canvas.drawCircle(
      c,
      r * 0.82,
      Paint()..color = tint.withValues(alpha: alpha),
    );
    final mark = Path()
      ..moveTo(c.dx - r * 0.38, c.dy + r * 0.02)
      ..lineTo(c.dx - r * 0.1, c.dy + r * 0.3)
      ..lineTo(c.dx + r * 0.4, c.dy - r * 0.28);
    canvas.drawPath(
      mark,
      Paint()
        ..color = Colors.white.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.28
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_DrawnZPainter old) =>
      old.progress != progress || old.color != color;
}
