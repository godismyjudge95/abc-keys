import 'package:abc_keys/game/letter.dart';
import 'package:abc_keys/game/phonics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every letter is in exactly one unit, in the Letters and Sounds order', () {
    expect(lettersInOrder.map((it) => it.lower).join(), 'satpinmdgockeurhbfljvwxyzq');
    expect(lettersInOrder.toSet(), Letter.values.toSet());
    expect(
      [for (var unit = 1; unit <= lastUnit; unit++) lettersInOrder.where((it) => it.unit == unit).length],
      [4, 4, 4, 3, 4, 7, 0, 0],
    );
    for (final letter in Letter.values) {
      expect(unitSpellings[letter.unit - 1], contains(letter.lower));
    }
  });

  test('C and K say the same sound, X says ks and Q says kw', () {
    expect(Letter.c.phoneme, Phoneme.k);
    expect(Letter.k.phoneme, Phoneme.k);
    expect(Letter.x.phoneme, Phoneme.ks);
    expect(Letter.q.phoneme, Phoneme.kw);
    expect(Letter.s.phoneme, Phoneme.s);
    expect(Phoneme.k.rawName, 'sound_k');
  });

  test('every key word has the sound of its letter, at the start but for X', () {
    for (final letter in Letter.values) {
      final text = letter.keyWord.text;
      if (letter == Letter.x) {
        expect(text, 'fox');
      } else {
        expect(text[0], letter.lower, reason: text);
      }
    }
  });

  test('sh ch th ng have key words with their sound; a single letter keeps its own', () {
    expect(
      [
        for (final text in ['sh', 'ch', 'th', 'ng', 's']) Grapheme.of(text).keyWord.text,
      ],
      ['ship', 'chick', 'bath', 'ring', 'sun'],
    );
    expect(Grapheme.of('sh').phoneme, Phoneme.sh);
  });

  test('two-letter boxes are one sound each', () {
    final duck = spellWords.firstWhere((it) => it.word.text == 'duck');
    expect(duck.boxes.map((it) => it.text), ['d', 'u', 'ck']);
    expect(duck.boxes.last.phoneme, Phoneme.k);
    expect(duck.letters, [Letter.d, Letter.u, Letter.c, Letter.k]);
    final fox = spellWords.firstWhere((it) => it.word.text == 'fox');
    expect(fox.boxes.map((it) => it.text), ['f', 'o', 'x']);
    final shell = spellWords.firstWhere((it) => it.word.text == 'shell');
    expect(shell.boxes.map((it) => it.text), ['sh', 'e', 'll']);
  });

  test("every word's boxes spell it, and its unit matches the teaching table", () {
    const table = {
      2: 'map man ant',
      3: 'cat dog pig cap can',
      4: 'sun cup rat pen ten duck rock sock',
      5: 'bed bus bat hat hut leg bug bell egg',
      6: 'fox ox web',
      7: 'ship fish shell chick bath ring',
      8: 'milk tent nest frog crab drum',
    };
    final expected = [
      for (final MapEntry(key: unit, value: words) in table.entries)
        for (final word in words.split(' ')) (word, unit),
    ];
    expect([for (final it in spellWords) (it.word.text, it.unit)], expected);
    for (final it in spellWords) {
      expect(it.boxes.map((box) => box.text).join(), it.word.text);
      expect(it.letters.map((letter) => letter.lower).join(), it.word.text);
    }
  });
}
