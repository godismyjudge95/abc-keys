import 'package:flutter/widgets.dart';

/// Grows and shrinks between [low] and [high] times its size, forever.
class Breathing extends StatefulWidget {
  const Breathing({super.key, required this.low, required this.high, required this.period, required this.child});

  final double low, high;
  final Duration period;
  final Widget child;

  @override
  State<Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<Breathing> with SingleTickerProviderStateMixin {
  late final _breathe = AnimationController(vsync: this, duration: widget.period)..repeat(reverse: true);

  @override
  void dispose() {
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: Tween(
      begin: widget.low,
      end: widget.high,
    ).animate(CurvedAnimation(parent: _breathe, curve: Curves.easeInOut)),
    child: widget.child,
  );
}
