import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:rive/rive.dart' as rive;

import '../game/mode.dart';
import 'mode_button.dart';
import 'owl.dart';
import 'theme.dart';

/// Owlivia waves in the middle, between big mode buttons. A letter key starts Play; the game handles that.
/// A small gear in the corner opens the grown-up screen after a long press.
class StartScreen extends StatelessWidget {
  const StartScreen({
    super.key,
    required this.owl,
    required this.onModeChosen,
    required this.onOwlTapped,
    required this.onGrownUp,
  });

  final rive.File owl;
  final ValueChanged<Mode> onModeChosen;
  final VoidCallback onOwlTapped;
  final VoidCallback onGrownUp;

  /// The width of a button column at the design size. A taller screen gives the owl more height, not the buttons less width.
  static const _columnWidth = 200.0;
  static const _gap = 16.0;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      _buttons(),
      Positioned(left: 2, top: 2, child: _HoldToOpen(onOpen: onGrownUp)),
    ],
  );

  Widget _buttons() => Padding(
    padding: const EdgeInsets.all(_gap),
    child: LayoutBuilder(
      builder: (context, box) {
        final owlSize = min(box.maxHeight, box.maxWidth - 2 * (_columnWidth + _gap));
        return Row(
          children: [
            Expanded(child: _column(Mode.values.sublist(0, 3))),
            const SizedBox(width: _gap),
            SizedBox.square(
              dimension: owlSize,
              child: Transform.translate(
                // Moves the slot right by the character's lean, so the owl itself is centered.
                offset: Offset(owlSize * Character.lean, 0),
                child: Owl(file: owl, mood: Mood.wave, onTap: onOwlTapped),
              ),
            ),
            const SizedBox(width: _gap),
            Expanded(child: _column(Mode.values.sublist(3))),
          ],
        );
      },
    ),
  );

  Widget _column(List<Mode> modes) => Column(
    children: [
      for (final (i, mode) in modes.indexed) ...[
        if (i > 0) const SizedBox(height: _gap),
        Expanded(
          child: SizedBox(
            width: double.infinity,
            child: ModeButton(mode: mode, filled: true, iconSize: 44, onTap: () => onModeChosen(mode)),
          ),
        ),
      ],
    ],
  );
}

/// A faint gear that opens only after [hold] of pressing, so a child's tap does nothing. It fills a ring while held.
class _HoldToOpen extends StatefulWidget {
  const _HoldToOpen({required this.onOpen});

  final VoidCallback onOpen;

  static const hold = Duration(seconds: 2);

  @override
  State<_HoldToOpen> createState() => _HoldToOpenState();
}

class _HoldToOpenState extends State<_HoldToOpen> with SingleTickerProviderStateMixin {
  late final AnimationController _held = AnimationController(vsync: this, duration: _HoldToOpen.hold)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _held.value = 0;
        widget.onOpen();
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
    label: 'Grown-ups: press and hold',
    child: Listener(
      onPointerDown: (_) => unawaited(_held.forward(from: 0)),
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: SizedBox.square(
        dimension: 32,
        child: AnimatedBuilder(
          animation: _held,
          builder: (context, _) => CustomPaint(painter: _Gear(_held.value)),
        ),
      ),
    ),
  );
}

class _Gear extends CustomPainter {
  const _Gear(this.held);

  final double held;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final ink = Paint()..color = Palette.ink.withValues(alpha: 0.3 + 0.5 * held);
    final teeth = Path();
    for (var i = 0; i < 8; i++) {
      final angle = i * pi / 4;
      teeth.addPolygon([
        for (final (a, d) in [(-0.2, 0.5), (-0.13, 0.78), (0.13, 0.78), (0.2, 0.5)])
          center + Offset(cos(angle + a), sin(angle + a)) * r * d,
      ], true);
    }
    canvas
      ..drawPath(teeth, ink)
      ..drawCircle(center, r * 0.55, ink)
      ..drawCircle(center, r * 0.22, Paint()..color = Palette.white);
    if (held > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r * 0.92),
        -pi / 2,
        2 * pi * held,
        false,
        Paint()
          ..color = Palette.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.12,
      );
    }
  }

  @override
  bool shouldRepaint(_Gear old) => old.held != held;
}
