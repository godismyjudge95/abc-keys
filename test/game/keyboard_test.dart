import 'package:abc_keys/game/keyboard.dart';
import 'package:abc_keys/game/letter.dart';
import 'package:flutter_test/flutter_test.dart';

Set<Letter> letters(String s) => s.split('').map(Letter.of).toSet();

void main() {
  test('the keyboard has every letter key exactly once', () {
    final keys = Keyboard.keys.map((it) => it.letter).toList()..sort((a, b) => a.index.compareTo(b.index));

    expect(keys, Letter.values);
  });

  test('the area around a key is the key and the keys that touch it', () {
    expect(Keyboard.area(Letter.g), letters('GFHTYVB'));
    expect(Keyboard.area(Letter.q), letters('QWA'));
    expect(Keyboard.area(Letter.m), letters('MNJK'));
  });
}
