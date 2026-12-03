import 'dart:async';

import 'package:flutter/material.dart';

/// A big, beautiful success overlay: a large checkmark that draws itself
/// in with a soft bounce, plus a short message, auto-dismissing after a
/// moment.
///
/// The checkmark follows the theme accent — primary blue in light mode,
/// Claude orange in dark mode. Use [showSuccessCheck] everywhere a save
/// or completion succeeds, instead of a plain success SnackBar.
Future<void> showSuccessCheck(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration autoDismiss = const Duration(milliseconds: 1600),
}) async {
  if (!context.mounted) return;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black54,
    barrierLabel: 'نجاح',
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (dialogContext, _, __) => SuccessOverlay(
      message: message,
      actionLabel: actionLabel,
      onAction: onAction == null
          ? null
          : () {
              Navigator.of(dialogContext).pop();
              onAction();
            },
      autoDismiss: autoDismiss,
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// The overlay content: animated check + message (+ optional action).
///
/// Exposed as a widget so it can be pumped in widget tests. In the app,
/// prefer [showSuccessCheck], which handles showing and auto-dismissal.
class SuccessOverlay extends StatefulWidget {
  const SuccessOverlay({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.autoDismiss = const Duration(milliseconds: 1600),
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration autoDismiss;

  @override
  State<SuccessOverlay> createState() => _SuccessOverlayState();
}

class _SuccessOverlayState extends State<SuccessOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _dismissTimer;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 850),
      vsync: this,
    )..forward();
    _dismissTimer = Timer(widget.autoDismiss, _dismiss);
  }

  void _dismiss() {
    if (_dismissed || !mounted) return;
    _dismissed = true;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = scheme.primary;
    final deepAccent = Color.alphaBlend(
      Colors.black.withValues(alpha: 0.18),
      accent,
    );
    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _AnimatedCheck(controller: _controller, accent: accent, deepAccent: deepAccent),
            const SizedBox(height: 20),
            AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final t = Curves.easeOut.transform(
                  Interval(0.55, 1.0).transform(_controller.value),
                );
                return Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(0, 8 * (1 - t)),
                    child: child,
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  widget.message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            if (widget.actionLabel != null) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: widget.onAction,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  widget.actionLabel!,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The checkmark itself: an expanding ring, a circle that pops in with
/// an elastic bounce, and a check stroke that draws itself.
class _AnimatedCheck extends StatelessWidget {
  const _AnimatedCheck({
    required this.controller,
    required this.accent,
    required this.deepAccent,
  });

  final AnimationController controller;
  final Color accent;
  final Color deepAccent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 124,
      height: 124,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Expanding ring.
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final t = Interval(0.1, 0.85).transform(controller.value);
              final eased = Curves.easeOut.transform(t);
              return Opacity(
                opacity: (1 - eased) * 0.55,
                child: Container(
                  width: 124 * (1 + 0.32 * eased),
                  height: 124 * (1 + 0.32 * eased),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: accent, width: 2.5),
                  ),
                ),
              );
            },
          ),
          // Circle that pops in with a soft bounce.
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final scale = Tween<double>(begin: 0.4, end: 1.0)
                  .animate(
                    CurvedAnimation(
                      parent: controller,
                      curve: const Interval(0.0, 0.65, curve: Curves.elasticOut),
                    ),
                  )
                  .value;
              final checkProgress = Interval(
                0.35,
                0.95,
                curve: Curves.easeOutCubic,
              ).transform(controller.value);
              return Transform.scale(
                scale: scale,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [accent, deepAccent],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.4),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: CustomPaint(
                    painter: _CheckPainter(
                      progress: checkProgress,
                      color: Colors.white,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Draws a check stroke progressively (0 → 1).
class _CheckPainter extends CustomPainter {
  _CheckPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final path = Path()
      ..moveTo(size.width * 0.26, size.height * 0.53)
      ..lineTo(size.width * 0.44, size.height * 0.70)
      ..lineTo(size.width * 0.76, size.height * 0.33);
    final metric = path.computeMetrics().first;
    final extracted = metric.extractPath(
      0,
      metric.length * progress.clamp(0.0, 1.0),
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(extracted, paint);
  }

  @override
  bool shouldRepaint(covariant _CheckPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
