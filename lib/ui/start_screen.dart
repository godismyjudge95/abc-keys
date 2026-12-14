import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:rive/rive.dart' as rive;

import '../game/mode.dart';
import 'mode_button.dart';
import 'owl.dart';

/// Owlivia waves in the middle, between big mode buttons. A letter key starts Play; the game handles that.
class StartScreen extends StatelessWidget {
  const StartScreen({super.key, required this.owl, required this.onModeChosen, required this.onOwlTapped});

  final rive.File owl;
  final ValueChanged<Mode> onModeChosen;
  final VoidCallback onOwlTapped;

  /// The width of a button column at the design size. A taller screen gives the owl more height, not the buttons less width.
  static const _columnWidth = 200.0;
  static const _gap = 16.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(_gap),
    child: LayoutBuilder(
      builder: (context, box) {
        final owlSize = min(box.maxHeight, box.maxWidth - 2 * (_columnWidth + _gap));
        return Row(
          children: [
            Expanded(child: _column(Mode.values.sublist(0, 2))),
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
            Expanded(child: _column(Mode.values.sublist(2))),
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
            child: ModeButton(mode: mode, filled: true, iconSize: 56, onTap: () => onModeChosen(mode)),
          ),
        ),
      ],
    ],
  );
}
