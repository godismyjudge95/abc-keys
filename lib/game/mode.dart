enum Mode {
  explore,
  findIt,
  abcOrder,
  picture,
  sounds,
  spell,
  words,
  families;

  /// These modes follow one child's progress, so they need to know who is playing.
  bool get needsLearner => this == sounds || this == spell || this == words || this == families;
}
