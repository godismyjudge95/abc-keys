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

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        Expanded(child: _column(Mode.values.sublist(0, 2))),
        const SizedBox(width: 16),
        AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, slot) => Transform.translate(
              // Moves the slot right by the character's lean, so the owl itself is centered.
              offset: Offset(slot.maxWidth * Character.lean, 0),
              child: Owl(file: owl, mood: Mood.wave, onTap: onOwlTapped),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(child: _column(Mode.values.sublist(2))),
      ],
    ),
  );

  Widget _column(List<Mode> modes) => Column(
    children: [
      for (final (i, mode) in modes.indexed) ...[
        if (i > 0) const SizedBox(height: 16),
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
