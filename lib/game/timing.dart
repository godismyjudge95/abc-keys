/// How long the game waits between its effects, in milliseconds.
abstract final class Timing {
  /// The shortest party. It lasts longer when its clips do, so the play-again question never cuts off the party line.
  static const celebration = Duration(milliseconds: 4000);

  /// The pause in presses before the next prompt. The prompt also waits for the answer to end.
  static const quiet = Duration(milliseconds: 1500);

  /// The time with no press after a prompt ends before the hint shows more.
  static const idle = Duration(milliseconds: 8000);

  /// A key waits this long before it counts. Another key in that time makes both a mash.
  static const mashWindow = Duration(milliseconds: 250);

  /// The silence after each clip in a Play effect.
  static const gap = Duration(milliseconds: 450);

  /// The silence before the first clip after the app comes back, while the audio device starts again.
  static const deviceStart = Duration(milliseconds: 500);
}
