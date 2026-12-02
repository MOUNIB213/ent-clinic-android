import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// In-app logo: a stylized ear with sound waves, drawn on a blue → green
/// gradient. Drawn with a [CustomPainter] so it scales crisply at any size
/// (the launcher icon is a raster version of the same motif, generated with
/// PIL — see `scripts/generate_launcher_icons.py` in the repo).
class ClinicLogo extends StatelessWidget {
  const ClinicLogo({super.key, this.size = 96, this.showBackground = true});

  final double size;
  final bool showBackground;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ClinicLogoPainter(showBackground: showBackground),
      ),
    );
  }
}

class _ClinicLogoPainter extends CustomPainter {
  _ClinicLogoPainter({required this.showBackground});

  final bool showBackground;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    if (showBackground) {
      final bgPaint = Paint()
        ..shader = AppTheme.logoGradient.createShader(rect);
      final rrect = RRect.fromRectAndRadius(
        rect,
        Radius.circular(size.width * 0.22),
      );
      canvas.drawRRect(rrect, bgPaint);
    }

    final double s = size.width;
    // Inset the motif so it breathes inside the rounded square.
    final double cx = s * 0.44;
    final double cy = s * 0.5;

    final earPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.055
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Outer ear: a "C" shape opening to the right.
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: s * 0.26),
      -math.pi * 0.62,
      math.pi * 1.35,
      false,
      earPaint,
    );

    // Inner ear canal: a smaller hook inside the outer curve.
    final innerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.05
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx + s * 0.02, cy + s * 0.03), radius: s * 0.13),
      -math.pi * 0.45,
      math.pi * 1.05,
      false,
      innerPaint,
    );

    // Earlobe dot.
    canvas.drawCircle(
      Offset(cx - s * 0.02, cy + s * 0.27),
      s * 0.035,
      Paint()..color = Colors.white,
    );

    // Sound waves radiating to the right of the ear.
    final wavePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.045
      ..strokeCap = StrokeCap.round;
    final waveCenter = Offset(cx + s * 0.06, cy);
    for (var i = 0; i < 3; i++) {
      final radius = s * (0.32 + i * 0.09);
      canvas.drawArc(
        Rect.fromCircle(center: waveCenter, radius: radius),
        -math.pi * 0.42,
        math.pi * 0.84,
        false,
        wavePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
