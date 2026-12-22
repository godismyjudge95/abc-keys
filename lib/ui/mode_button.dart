import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/letter.dart';
import '../game/mode.dart';
import '../profiles/profiles.dart';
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
    Mode.sounds => SizedBox(
      width: iconSize * 1.6,
      height: iconSize,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Label('s', size: iconSize, color: ink),
          SizedBox(width: iconSize * 0.08),
          SizedBox(
            width: iconSize * 0.45,
            height: iconSize * 0.8,
            child: CustomPaint(painter: _SoundWaves(ink)),
          ),
        ],
      ),
    ),
    Mode.spell => SizedBox(
      height: iconSize,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, char) in 'cat'.split('').indexed) ...[
            if (i > 0) SizedBox(width: iconSize * 0.08),
            Container(
              width: iconSize * 0.62,
              height: iconSize * 0.78,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: ink, width: max(1.5, iconSize * 0.06)),
                borderRadius: BorderRadius.circular(iconSize * 0.12),
              ),
              child: Label(char, size: iconSize * 0.5, color: ink),
            ),
          ],
        ],
      ),
    ),
  };
}

/// Two arcs coming out of a letter, as from a speaker.
class _SoundWaves extends CustomPainter {
  const _SoundWaves(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.16
      ..strokeCap = StrokeCap.round;
    final center = Offset(0, size.height / 2);
    for (final radius in [size.width * 0.45, size.width * 0.88]) {
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), -0.75, 1.5, false, paint);
    }
  }

  @override
  bool shouldRepaint(_SoundWaves old) => old.color != color;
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

class AvatarPicture extends StatelessWidget {
  const AvatarPicture(this.avatar, {super.key});

  final Avatar avatar;

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/pictures/${avatar.picture}.png', semanticLabel: avatar.name, fit: BoxFit.contain);
}
