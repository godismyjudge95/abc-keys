/// How long the game waits between its effects, in milliseconds.
abstract final class Timing {
  /// The shortest party. It lasts longer when its clips do, so the play-again question never cuts off the party line.
  static const celebration = Duration(milliseconds: 4000);

  /// The pause in presses before the next prompt. The prompt also waits for the answer to end.
  static const quiet = Duration(milliseconds: 1500);

  /// The time with no press after a prompt ends before the hint shows more.
  static const idle = Duration(milliseconds: 8000);

  /// The silence after each clip in a Play effect.
  static const gap = Duration(milliseconds: 450);
}
