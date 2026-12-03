import 'package:flutter/material.dart';

/// Staggered entrance: fades in while sliding gently upward.
///
/// Wrap list items and cards with an increasing [index] so a screen
/// settles in one item at a time instead of appearing all at once. The
/// delay is capped so long lists never feel slow.
class Entrance extends StatefulWidget {
  const Entrance({
    super.key,
    required this.index,
    required this.child,
    this.delayPerItem = const Duration(milliseconds: 55),
    this.maxDelay = const Duration(milliseconds: 350),
  });

  final int index;
  final Widget child;

  /// Delay added per item index.
  final Duration delayPerItem;

  /// The delay never exceeds this, so item 40 doesn't wait forever.
  final Duration maxDelay;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 420),
      vsync: this,
    );
    final delay = Duration(
      milliseconds: (widget.index * widget.delayPerItem.inMilliseconds)
          .clamp(0, widget.maxDelay.inMilliseconds),
    );
    Future.delayed(delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - t)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
