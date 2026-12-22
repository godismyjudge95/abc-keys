import 'package:flutter/widgets.dart';

import '../game/letter.dart';
import '../game/mode.dart';

abstract final class Palette {
  static const skyTop = Color(0xFFBFE9FF);
  static const skyBottom = Color(0xFFFFF1C9);
  static const ink = Color(0xFF3B2E5A);
  static const star = Color(0xFFFFC83D);
  static const white = Color(0xFFFFFFFF);
  static const confetti = [
    Color(0xFFFF5A5F),
    Color(0xFFFFB400),
    Color(0xFF00A699),
    Color(0xFF7B61FF),
    Color(0xFF3EC1F3),
    Color(0xFFFF7AC6),
    Color(0xFF8BD346),
  ];
  static const sky = BoxDecoration(
    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [skyTop, skyBottom]),
  );
}

const _letterColors = [
  Color(0xFFFF5A5F),
  Color(0xFFFF8A3D),
  Color(0xFFF5B400),
  Color(0xFF5CC15A),
  Color(0xFF14B8A6),
  Color(0xFF3EA6F3),
  Color(0xFF6C7BFF),
  Color(0xFF9B5DE5),
  Color(0xFFE85DBA),
];

extension LetterColor on Letter {
  Color get color => _letterColors[index % _letterColors.length];
}

extension ModeLook on Mode {
  Color get color => switch (this) {
    Mode.explore => const Color(0xFFFF8A3D),
    Mode.findIt => const Color(0xFF9B5DE5),
    Mode.abcOrder => const Color(0xFF3FB950),
    Mode.picture => const Color(0xFF3EA6F3),
    Mode.sounds => const Color(0xFFE85DBA),
    Mode.spell => const Color(0xFF14B8A6),
    Mode.words => const Color(0xFFFF5A5F),
    Mode.families => const Color(0xFF6C7BFF),
  };

  /// The name is for grown-ups; the icon is for the child.
  String get label => switch (this) {
    Mode.explore => 'Play',
    Mode.findIt => 'Find',
    Mode.abcOrder => 'A to Z',
    Mode.picture => 'Pictures',
    Mode.sounds => 'Sounds',
    Mode.spell => 'Spell',
    Mode.words => 'Words',
    Mode.families => 'Families',
  };
}

/// Bold Fredoka text, one line high, at [size] logical pixels.
class Label extends StatelessWidget {
  const Label(this.text, {super.key, required this.size, required this.color});

  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    maxLines: 1,
    softWrap: false,
    style: TextStyle(fontFamily: 'Fredoka', fontWeight: FontWeight.w700, fontSize: size, height: 1, color: color),
  );
}
