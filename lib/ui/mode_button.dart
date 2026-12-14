import 'package:flutter/widgets.dart';

import '../game/letter.dart';
import '../game/mode.dart';
import 'theme.dart';

/// A mode's icon over its name. The name is for grown-ups; the icon is for the child.
class ModeButton extends StatelessWidget {
  const ModeButton({super.key, required this.mode, required this.filled, required this.iconSize, required this.onTap});

  final Mode mode;
  final bool filled;
  final double iconSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = filled ? Palette.white : mode.color;
    final elevation = filled ? 6.0 : 2.0;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: filled ? mode.color : Palette.white,
            border: Border.all(color: mode.color, width: 3),
            borderRadius: BorderRadius.circular(iconSize * 0.85),
            boxShadow: [shadow(elevation)],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _icon(ink),
              Label(mode.label, size: iconSize / 2, color: ink),
            ],
          ),
        ),
      ),
    );
  }

  Widget _icon(Color ink) => switch (mode) {
    Mode.explore => Label('Aa', size: iconSize, color: ink),
    Mode.findIt => Label('?', size: iconSize, color: ink),
    Mode.abcOrder => Label('ABC', size: iconSize, color: ink),
    Mode.picture => SizedBox.square(dimension: iconSize * 1.15, child: Picture(Letter.a.word)),
  };
}

/// A soft drop shadow like a Material surface raised by [elevation].
BoxShadow shadow(double elevation) =>
    BoxShadow(color: const Color(0x38000000), blurRadius: elevation * 1.5, offset: Offset(0, elevation / 2));

class Picture extends StatelessWidget {
  const Picture(this.word, {super.key});

  final Word word;

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/pictures/${word.picture}.png', semanticLabel: word.text, fit: BoxFit.contain);
}
