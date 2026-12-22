import 'package:abc_keys/game/game.dart';
import 'package:abc_keys/game/letter.dart';
import 'package:abc_keys/keys.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Retry;

KeyEvent _down(LogicalKeyboardKey key) =>
    KeyDownEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: key, timeStamp: Duration.zero);

void main() {
  test('each letter key presses its letter', () {
    final keys = [for (var i = 0; i < 26; i++) LogicalKeyboardKey(LogicalKeyboardKey.keyA.keyId + i)];
    final letters = [
      for (final key in keys) (gameEventFor(_down(key), withShortcutModifier: false) as LetterPressed).letter,
    ];
    expect(letters, Letter.values);
  });

  test('space and both enter keys say the prompt again', () {
    for (final key in [LogicalKeyboardKey.space, LogicalKeyboardKey.enter, LogicalKeyboardKey.numpadEnter]) {
      expect(gameEventFor(_down(key), withShortcutModifier: false), isA<Repeat>());
    }
  });

  test('1, 2 and 3, on the top row or the number pad, pick the first, second and third picture', () {
    for (final (keys, index) in [
      ([LogicalKeyboardKey.digit1, LogicalKeyboardKey.numpad1], 0),
      ([LogicalKeyboardKey.digit2, LogicalKeyboardKey.numpad2], 1),
      ([LogicalKeyboardKey.digit3, LogicalKeyboardKey.numpad3], 2),
    ]) {
      for (final key in keys) {
        expect((gameEventFor(_down(key), withShortcutModifier: false) as ChoicePicked).index, index);
      }
    }
    expect(gameEventFor(_down(LogicalKeyboardKey.digit1), withShortcutModifier: true), isNull);
  });

  test('other keys, held keys and shortcuts are not game keys', () {
    expect(gameEventFor(_down(LogicalKeyboardKey.digit4), withShortcutModifier: false), isNull);
    expect(gameEventFor(_down(LogicalKeyboardKey.escape), withShortcutModifier: false), isNull);
    expect(gameEventFor(_down(LogicalKeyboardKey.keyR), withShortcutModifier: true), isNull);
    final held = KeyRepeatEvent(
      physicalKey: PhysicalKeyboardKey.keyA,
      logicalKey: LogicalKeyboardKey.keyA,
      timeStamp: Duration.zero,
    );
    expect(gameEventFor(held, withShortcutModifier: false), isNull);
  });
}
