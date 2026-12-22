import 'dart:math';

import 'package:abc_keys/game/game.dart';
import 'package:abc_keys/game/phonics.dart';
import 'package:abc_keys/game/progress.dart';
import 'package:abc_keys/game/words.dart';
import 'package:flutter_test/flutter_test.dart';

const today = 20000;

SpellWord word(String text) => spellWords.firstWhere((it) => it.word.text == text);

List<SpellWord> words(String texts) => texts.split(' ').map(word).toList();

extension on Progress {
  Progress right(Item item, Day day) => answered(item, day, firstTry: true, missed: false);

  Progress master(String spelling) {
    final item = SoundItem(Grapheme.of(spelling));
    return right(item, today - 1).right(item, today).right(item, today);
  }
}

void main() {
  group('distractors', () {
    test('words with the same vowel and last sound come first: cat gets two of hat, rat, bat and ant', () {
      for (var seed = 0; seed < 20; seed++) {
        final picked = distractors(word('cat'), spellWords, Random(seed));
        expect(picked.length, 2);
        expect(words('hat rat bat ant'), containsAll(picked));
      }
    });

    test('then words with the same first sound: with the first eight words, cat gets ant and cap or can', () {
      final open = words('map man ant cat dog pig cap can');
      final seen = <SpellWord>{};
      for (var seed = 0; seed < 20; seed++) {
        final picked = distractors(word('cat'), open, Random(seed));
        expect(picked.first, word('ant'));
        expect(words('cap can'), contains(picked.last));
        seen.add(picked.last);
      }
      expect(seen, words('cap can').toSet(), reason: 'ties break at random');
    });

    test('then any open word, never the target, and never the same picture twice', () {
      final open = words('map man ant cat dog pig cap can');
      for (var seed = 0; seed < 20; seed++) {
        final picked = distractors(word('dog'), open, Random(seed));
        expect(picked.length, 2);
        expect(picked, isNot(contains(word('dog'))));
        expect(picked.map((it) => it.word.picture).toSet().length, 2);
      }
    });
  });

  group('the form of a Words question', () {
    test('a child who does not know every sound of the word hears it', () {
      expect(WordsForm.of(word('cat'), const Progress()), WordsForm.listen);
      expect(WordsForm.of(word('cat'), const Progress().master('c').master('a')), WordsForm.listen);
    });

    test('a child who knows every sound of the word reads it', () {
      expect(WordsForm.of(word('cat'), const Progress().master('c').master('a').master('t')), WordsForm.read);
    });

    test('the letters of the units below a level a grown-up set count as known', () {
      const level4 = Progress(manualUnit: 4);
      expect(WordsForm.of(word('cat'), level4), WordsForm.read);
      expect(WordsForm.of(word('hut'), level4.master('h')), WordsForm.listen, reason: 'u is in unit 4 itself');
      expect(WordsForm.of(word('hut'), level4.master('u')), WordsForm.listen, reason: 'h is in unit 5');
      expect(WordsForm.of(word('hut'), level4.master('h').master('u')), WordsForm.read);
    });

    test('ck, which Sounds does not ask for, is known when c or k is', () {
      final known = const Progress().master('d').master('u');
      expect(WordsForm.of(word('duck'), known), WordsForm.listen);
      expect(WordsForm.of(word('duck'), known.master('k')), WordsForm.read);
      expect(WordsForm.of(word('duck'), known.master('c')), WordsForm.read);
    });

    test('sh needs its own Sounds item', () {
      final known = const Progress().master('i').master('p').master('s').master('h');
      expect(WordsForm.of(word('ship'), known), WordsForm.listen);
      expect(WordsForm.of(word('ship'), known.master('sh')), WordsForm.read);
    });
  });

  test('reading a word and spelling it are known apart', () {
    final read = ReadItem(word('cat'));
    expect(read.id, 'read:cat');
    expect(Item.byId('read:cat'), read);
    expect(Item.byId('word:cat'), WordItem(word('cat')));
    final p = const Progress().right(read, today);
    expect(p.stageOf(WordItem(word('cat'))), ItemStage.notSeen);
  });

  test('a Words lesson follows the Spell rules: no cap on new words, open words at random', () {
    final lesson = const Progress().lesson(ItemKind.read, today, Random(1));
    expect(lesson.length, lessonLength);
    expect(lesson.toSet().length, lessonLength, reason: 'five new words, where Sounds would take two');
    expect(words('map man ant cat dog pig cap can').map(ReadItem.new), containsAll(lesson));
  });
}
