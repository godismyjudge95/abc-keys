import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

import 'theme.dart';

/// A faint icon for grown-ups that acts only after [hold] of pressing, so a child's tap does nothing. A ring fills
/// around it while held. [icon] paints the icon for how far the hold is, from 0 to 1.
class HoldButton extends StatefulWidget {
  const HoldButton({super.key, required this.label, required this.icon, required this.onHeld});

  final String label;
  final CustomPainter Function(double held) icon;
  final VoidCallback onHeld;

  static const hold = Duration(seconds: 2);

  /// The icon's ink: faint at rest, darker while held.
  static Color ink(double held) => Palette.ink.withValues(alpha: 0.3 + 0.5 * held);

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> with SingleTickerProviderStateMixin {
  late final AnimationController _held = AnimationController(vsync: this, duration: HoldButton.hold)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _held.value = 0;
        widget.onHeld();
      }
    });

  void _release() => unawaited(_held.animateBack(0, duration: const Duration(milliseconds: 150)));

  @override
  void dispose() {
    _held.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${widget.label}: press and hold',
    child: Listener(
      onPointerDown: (_) => unawaited(_held.forward(from: 0)),
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: SizedBox.square(
        dimension: 32,
        child: AnimatedBuilder(
          animation: _held,
          builder: (context, _) =>
              CustomPaint(painter: widget.icon(_held.value), foregroundPainter: _Ring(_held.value)),
        ),
      ),
    ),
  );
}

class _Ring extends CustomPainter {
  const _Ring(this.held);

  final double held;

  @override
  void paint(Canvas canvas, Size size) {
    if (held == 0) return;
    final r = size.shortestSide / 2;
    canvas.drawArc(
      Rect.fromCircle(center: size.center(Offset.zero), radius: r * 0.92),
      -pi / 2,
      2 * pi * held,
      false,
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.12,
    );
  }

  @override
  bool shouldRepaint(_Ring old) => old.held != held;
}
