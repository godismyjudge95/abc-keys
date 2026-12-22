import 'dart:io';

import 'package:abc_keys/game/clip.dart';
import 'package:abc_keys/game/families.dart';
import 'package:abc_keys/game/phonics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('there are 5 to 7 families of 3 to 4 words', () {
    expect(families.length, inInclusiveRange(5, 7));
    for (final family in families) {
      expect(family.words.length, inInclusiveRange(3, 4), reason: '$family');
    }
  });

  test('every word is its first letter and the ending, and no two words of a family share a first letter', () {
    for (final family in families) {
      for (final word in family.words) {
        expect(family.wordFor(family.onsetOf(word)), word, reason: '${word.text} in $family');
      }
      expect(family.words.map(family.onsetOf).toSet().length, family.words.length, reason: '$family');
    }
  });

  test('every family word has a picture and a say clip', () {
    for (final word in families.expand((it) => it.words)) {
      expect(File('assets/pictures/${word.picture}.png').existsSync(), isTrue, reason: word.text);
      expect(Clip.all, contains(SayWord(word)));
      expect(File('assets/audio/${SayWord(word).rawName}.wav').existsSync(), isTrue, reason: word.text);
    }
  });

  test('a family opens when the level covers its letters; below the first, the first families open', () {
    expect(families.first.unit, 5, reason: 'h, b and f are unit 5');
    expect(families.firstWhere((it) => it.ending == 'ing').unit, 7);
    expect(familiesFor(1), familiesFor(5));
    expect(familiesFor(5).every((it) => it.unit == 5), isTrue);
    expect(familiesFor(lastUnit), families);
  });
}
