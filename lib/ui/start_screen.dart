import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:rive/rive.dart' as rive;

import '../game/mode.dart';
import 'hold_button.dart';
import 'mode_button.dart';
import 'owl.dart';
import 'theme.dart';

/// The menu: Owlivia waves at the left, and the mode buttons fill a grid at the right. A letter key starts Play; the
/// game handles that. A small gear in the corner opens the grown-up screen after a long press. A dot on it says an
/// update is ready there.
class StartScreen extends StatelessWidget {
  const StartScreen({
    super.key,
    required this.owl,
    required this.onModeChosen,
    required this.onOwlTapped,
    required this.onGrownUp,
    this.updateAvailable = false,
  });

  final rive.File owl;
  final ValueChanged<Mode> onModeChosen;
  final VoidCallback onOwlTapped;
  final VoidCallback onGrownUp;
  final bool updateAvailable;

  static const _owlSize = 230.0;
  static const _gap = 14.0;
  static const _columns = 4;

  /// Room above the grid for the web download badge, which sits at the top in the middle.
  static const _top = 58.0;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Padding(
        padding: const EdgeInsets.all(_gap),
        child: Row(
          children: [
            SizedBox.square(
              dimension: _owlSize,
              child: Transform.translate(
                // Moves the slot right by the character's lean, so the owl itself is centered.
                offset: const Offset(_owlSize * Character.lean, 0),
                child: Owl(file: owl, mood: Mood.wave, onTap: onOwlTapped),
              ),
            ),
            const SizedBox(width: _gap),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: _top - _gap),
                child: _grid(),
              ),
            ),
          ],
        ),
      ),
      Positioned(
        left: 2,
        top: 2,
        child: HoldButton(label: 'Grown-ups', icon: _Gear.new, onHeld: onGrownUp),
      ),
      if (updateAvailable)
        Positioned(
          left: 25,
          top: 2,
          child: IgnorePointer(
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: Palette.star,
                shape: BoxShape.circle,
                border: Border.all(color: Palette.white, width: 1.5),
              ),
            ),
          ),
        ),
    ],
  );

  /// [_columns] buttons a row. More modes add rows, and the buttons get shorter, not narrower.
  Widget _grid() {
    const modes = Mode.values;
    final rows = (modes.length / _columns).ceil();
    return Column(
      children: [
        for (var row = 0; row < rows; row++) ...[
          if (row > 0) const SizedBox(height: _gap),
          Expanded(
            child: Row(
              children: [
                for (var column = 0; column < _columns; column++) ...[
                  if (column > 0) const SizedBox(width: _gap),
                  Expanded(child: _button(modes.elementAtOrNull(row * _columns + column))),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _button(Mode? mode) => mode == null
      ? const SizedBox.shrink()
      : SizedBox.expand(
          child: ModeButton(mode: mode, filled: true, iconSize: 40, onTap: () => onModeChosen(mode)),
        );
}

class _Gear extends CustomPainter {
  const _Gear(this.held);

  final double held;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final ink = Paint()..color = HoldButton.ink(held);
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
  }

  @override
  bool shouldRepaint(_Gear old) => old.held != held;
}
