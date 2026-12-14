import 'dart:math';

import 'letter.dart';

/// The letter keys of a US desktop keyboard, where the child looks for the key. Positions are in key widths: [column]
/// is the left edge of the key and [row] counts down from the top letter row.
final class KeyCap {
  const KeyCap(this.letter, this.row, this.column);

  final Letter letter;
  final int row;
  final double column;
}

abstract final class Keyboard {
  /// Each row and how far it starts right of the row above, as on a real keyboard.
  static const _rows = [('QWERTYUIOP', 0.0), ('ASDFGHJKL', 0.25), ('ZXCVBNM', 0.75)];

  static final List<KeyCap> keys = [
    for (final (row, (letters, offset)) in _rows.indexed)
      for (final (i, char) in letters.split('').indexed) KeyCap(Letter.of(char), row, offset + i),
  ];

  /// The space bar's left and right edges.
  static const spaceStart = 2.25;
  static const spaceEnd = 8.5;
  static const spaceRow = 3;
  static const width = 10.0;

  /// How far from a key's middle another key's middle may be and still touch it. A row is one key width high.
  static const _touching = 1.3;

  static final _byLetter = {for (final key in keys) key.letter: key};

  /// [letter]'s key and the keys that touch it.
  static Set<Letter> area(Letter letter) {
    final key = _byLetter[letter]!;
    return {
      for (final other in keys)
        if (sqrt(pow(other.column - key.column, 2) + pow(other.row - key.row, 2)) <= _touching) other.letter,
    };
  }
}
