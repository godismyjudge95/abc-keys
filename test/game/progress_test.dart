import 'dart:convert';
import 'dart:math';

import 'package:abc_keys/game/phonics.dart';
import 'package:abc_keys/game/progress.dart';
import 'package:flutter_test/flutter_test.dart';

SoundItem sound(String text) => SoundItem(Grapheme.of(text));

WordItem word(String text) => WordItem(spellWords.firstWhere((it) => it.word.text == text));

const today = 20000;

extension on Progress {
  Progress right(Item item, Day day) => answered(item, day, firstTry: true, missed: false);

  /// Three first-try answers on two days, ending on [day].
  Progress master(Item item, [Day day = today]) => right(item, day - 1).right(item, day).right(item, day);
}

void main() {
  late Random random;
  setUp(() => random = Random(7));

  group('mastery', () {
    test('needs three first-try answers on at least two days', () {
      final sameDay = const Progress().right(sound('s'), today).right(sound('s'), today).right(sound('s'), today);
      expect(sameDay.stageOf(sound('s')), ItemStage.learning);
      expect(sameDay.right(sound('s'), today + 1).stageOf(sound('s')), ItemStage.mastered);
    });

    test('a miss makes the item a learning item again', () {
      final mastered = const Progress().master(sound('s'));
      final missed = mastered.answered(sound('s'), today, firstTry: false, missed: true);
      expect(missed.records[sound('s')], const ItemRecord(lastSeen: today));
      expect(missed.stageOf(sound('s')), ItemStage.learning);
    });

    test('an answer with help counts as seen and keeps the streak', () {
      final p = const Progress()
          .right(sound('s'), today)
          .answered(sound('s'), today + 1, firstTry: false, missed: false);
      expect(p.records[sound('s')]!.streak, 1);
      expect(p.records[sound('s')]!.lastSeen, today + 1);
    });

    test('keeps the last three days only', () {
      var p = const Progress();
      for (var day = today; day < today + 5; day++) {
        p = p.right(sound('s'), day);
      }
      expect(p.records[sound('s')]!.days, [today + 2, today + 3, today + 4]);
    });
  });

  group('review', () {
    test('a newly mastered item is due the next day, then after 3 and 7 days, and stays at 7', () {
      var p = const Progress().master(sound('s'));
      expect(p.records[sound('s')]!.due, today + 1);
      p = p.right(sound('s'), today + 1);
      expect((p.records[sound('s')]!.reviewStep, p.records[sound('s')]!.due), (1, today + 4));
      p = p.right(sound('s'), today + 2);
      expect(p.records[sound('s')]!.due, today + 4, reason: 'an answer before the due day does not move it');
      p = p.right(sound('s'), today + 4);
      expect((p.records[sound('s')]!.reviewStep, p.records[sound('s')]!.due), (2, today + 11));
      p = p.right(sound('s'), today + 11);
      expect((p.records[sound('s')]!.reviewStep, p.records[sound('s')]!.due), (2, today + 18));
    });
  });

  group('units', () {
    test('start at 1, and the grown-up unit or a higher opened one counts', () {
      expect(const Progress().unit, 1);
      expect(const Progress(manualUnit: 4).unit, 4);
      final opened = const Progress(manualUnit: 1).master(sound('s')).master(sound('a')).master(sound('t'));
      expect(opened.unit, 2);
      expect(opened.withManualUnit(5).unit, 5);
      expect(opened.withManualUnit(99).manualUnit, 8);
    });

    test('a unit opens when all but one letter of the unit before are mastered', () {
      final two = const Progress().master(sound('s')).master(sound('a'));
      expect(two.autoUnit, 1);
      expect(two.master(sound('p')).autoUnit, 2);
    });

    test('a unit opens only after the one before it', () {
      final p = const Progress().master(sound('i')).master(sound('n')).master(sound('m'));
      expect(p.autoUnit, 1, reason: 'unit 2 is not open');
      expect(p.master(sound('s')).master(sound('a')).master(sound('t')).autoUnit, 3);
    });

    test('unit 5 needs two of the three single letters of unit 4', () {
      var p = const Progress(manualUnit: 4);
      for (final c in ['g', 'o', 'c']) {
        p = p.master(sound(c));
      }
      expect(p.autoUnit, 1, reason: 'units 1 to 3 were set by hand');
      p = const Progress();
      for (final c in 'satpinmgoc'.split('')) {
        p = p.master(sound(c));
      }
      expect(p.autoUnit, 4);
      expect(p.master(sound('e')).autoUnit, 4);
      expect(p.master(sound('e')).master(sound('u')).autoUnit, 5);
    });

    test('units 7 and 8 open by spell words', () {
      var p = const Progress();
      for (final letter in lettersInOrder.where((it) => it.unit <= 5)) {
        p = p.master(SoundItem(letter.grapheme));
      }
      expect(p.autoUnit, 6);
      p = p.master(word('map')).master(word('cat'));
      expect(p.autoUnit, 6);
      p = p.master(word('fox'));
      expect(p.autoUnit, 7);
      p = p.master(word('ship')).master(word('fish'));
      expect(p.autoUnit, 7);
      expect(p.master(word('ring')).autoUnit, 8);
    });

    test('unit 7 also opens by all but one letter of unit 6, and unit 8 still needs words', () {
      var p = const Progress();
      for (final letter in lettersInOrder.where((it) => it.unit <= 5)) {
        p = p.master(SoundItem(letter.grapheme));
      }
      for (final c in 'jvwxy'.split('')) {
        p = p.master(sound(c));
      }
      expect(p.autoUnit, 6);
      p = p.master(sound('z'));
      expect(p.autoUnit, 7);
      for (final c in ['sh', 'ch', 'th', 'ng']) {
        p = p.master(sound(c));
      }
      expect(p.autoUnit, 7);
    });
  });

  group('lesson', () {
    test('a new child meets s and a, about evenly', () {
      final lesson = const Progress().lesson(ItemKind.sound, today, random);
      expect(lesson.length, lessonLength);
      expect(lesson.toSet(), {sound('s'), sound('a')});
      expect(lesson.where((it) => it == sound('s')).length, inInclusiveRange(2, 3));
    });

    test('the order changes from lesson to lesson, so a child cannot answer from it', () {
      final orders = {
        for (var seed = 0; seed < 30; seed++) const Progress().lesson(ItemKind.sound, today, Random(seed)).join(','),
      };
      expect(orders.length, greaterThan(3));
      expect(
        orders,
        contains(
          predicate<String>(
            (it) =>
                !{'sound:s,sound:a,sound:s,sound:a,sound:s', 'sound:a,sound:s,sound:a,sound:s,sound:a'}.contains(it),
          ),
        ),
      );
    });

    test(
      'a lesson has at most two new letters of the child unit, and with three or more items none twice in a row',
      () {
        var p = const Progress();
        for (final c in ['s', 'a', 't', 'p', null]) {
          for (var seed = 0; seed < 20; seed++) {
            final lesson = p.lesson(ItemKind.sound, today, Random(seed));
            expect(lesson.length, lessonLength);
            expect(lesson.where((it) => p.records[it] == null).toSet().length, lessThanOrEqualTo(2), reason: '$lesson');
            if (lesson.toSet().length < 3) continue;
            for (var i = 1; i < lesson.length; i++) {
              expect(lesson[i], isNot(lesson[i - 1]), reason: 'no item twice in a row in $lesson');
            }
          }
          if (c != null) p = p.right(sound(c), today);
        }
      },
    );

    test('new letters of the child unit, then learning letters least recently seen first, then due reviews', () {
      final p = const Progress()
          .master(sound('p'), today - 1)
          .right(sound('t'), today - 1)
          .right(sound('s'), today - 3);
      final lesson = p.lesson(ItemKind.sound, today, random);
      expect(lesson.toSet(), {sound('a'), sound('s'), sound('t'), sound('p')});
    });

    test('when a grown-up raises the level, lower letters come as review at random, with two new letters', () {
      final p = const Progress(manualUnit: 3);
      final lowers = <Item>{};
      for (var seed = 0; seed < 30; seed++) {
        final lesson = p.lesson(ItemKind.sound, today, Random(seed));
        final current = lesson.where((it) => it.unit == 3).toSet();
        expect(current, {sound('g'), sound('o')}, reason: 'the first two new letters of unit 3, in teaching order');
        lowers.addAll(lesson.where((it) => it.unit < 3));
        expect(lesson.toSet().length, 5);
      }
      expect(lowers.length, greaterThan(5), reason: 'lower letters vary from lesson to lesson');
    });

    test('a level 7 child meets sh ch th ng, at most two new ones in a lesson, with lower sounds as review', () {
      final digraphs = {sound('sh'), sound('ch'), sound('th'), sound('ng')};
      final p = const Progress(manualUnit: 7);
      for (var seed = 0; seed < 30; seed++) {
        final lesson = p.lesson(ItemKind.sound, today, Random(seed));
        expect(lesson.length, lessonLength);
        expect(lesson.where((it) => it.unit == 7).toSet(), {sound('sh'), sound('ch')}, reason: 'in teaching order');
        expect(lesson.where((it) => it.unit < 7).toSet().length, 3);
        for (var i = 1; i < lesson.length; i++) {
          expect(lesson[i], isNot(lesson[i - 1]));
        }
      }
      final seen = p.right(sound('sh'), today - 1).right(sound('ch'), today - 1);
      final next = seen.lesson(ItemKind.sound, today, random).toSet();
      expect(next.intersection(digraphs), {sound('sh'), sound('ch'), sound('th'), sound('ng')});
    });

    test('a new child spells five of the open words, different ones in different lessons', () {
      final seen = <Item>{};
      for (var seed = 0; seed < 30; seed++) {
        final lesson = const Progress().lesson(ItemKind.word, today, Random(seed));
        expect(lesson.toSet().length, 5);
        expect(lesson.every((it) => it.unit <= 3), isTrue);
        seen.addAll(lesson);
      }
      expect(seen.length, spellWords.where((it) => it.unit <= 3).length);
    });

    test('a word missed or helped last time comes back in the next lesson', () {
      final p = const Progress().answered(word('dog'), today, firstTry: false, missed: true);
      for (var seed = 0; seed < 20; seed++) {
        expect(p.lesson(ItemKind.word, today, Random(seed)), contains(word('dog')));
      }
    });

    test('sounds come from open units up to 7, words from units up to the child unit or 3', () {
      final sounds = const Progress(manualUnit: 8).lesson(ItemKind.sound, today, random);
      expect(sounds.every((it) => it.unit <= 7), isTrue);
      expect(const Progress(manualUnit: 6).lesson(ItemKind.sound, today, random).every((it) => it.unit <= 6), isTrue);
      final seenAll = spellWords.where((it) => it.unit <= 3).fold(const Progress(), (p, w) => p.right(WordItem(w), 1));
      expect(seenAll.lesson(ItemKind.word, today, random).every((it) => it.unit <= 3), isTrue);
    });

    test('a missed item comes back after two other items, or at the end', () {
      expect(requeue(['a', 'b', 'c', 'd', 'e'], 0), ['a', 'b', 'c', 'a', 'd', 'e']);
      expect(requeue(['a', 'b', 'c', 'd', 'e'], 3), ['a', 'b', 'c', 'd', 'e', 'd']);
    });
  });

  group('Sounds items', () {
    test('sh ch th ng are Sounds items of unit 7, after the 26 letters', () {
      final items = ItemKind.sound.items;
      expect(items.length, 30);
      expect(
        [for (final it in items.skip(26)) (it.id, it.unit)],
        [('sound:sh', 7), ('sound:ch', 7), ('sound:th', 7), ('sound:ng', 7)],
      );
      expect(Item.byId('sound:sh'), sound('sh'));
      expect(Item.byId('sound:s'), sound('s'));
    });

    test('ck, ll and gg are not Sounds items: one letter already says their sound', () {
      final ids = ItemKind.sound.items.map((it) => it.id).toSet();
      for (final text in ['ck', 'll', 'gg']) {
        expect(ids, isNot(contains('sound:$text')));
      }
    });
  });

  test('progress saved before two-letter sounds still loads', () {
    const saved =
        '{"v":1,"manualUnit":2,"records":{'
        '"sound:s":{"streak":3,"days":[19998,19999],"lastSeen":19999,"reviewStep":0,"due":20000},'
        '"sound:k":{"streak":1,"days":[19999],"lastSeen":19999,"reviewStep":0,"due":null},'
        '"word:duck":{"streak":0,"days":[],"lastSeen":19999,"reviewStep":0,"due":null}}}';
    final p = Progress.fromJson(jsonDecode(saved) as Map<String, Object?>);
    expect(p.manualUnit, 2);
    expect(p.records.keys.toSet(), {sound('s'), sound('k'), word('duck')});
    expect(p.stageOf(sound('s')), ItemStage.mastered);
    expect(p.records[sound('k')]!.streak, 1);
  });

  test('progress survives a JSON round trip, and unknown items are dropped', () {
    final p = const Progress(manualUnit: 3).master(sound('s')).right(sound('sh'), today).right(word('duck'), today);
    final json = jsonDecode(jsonEncode(p.toJson())) as Map<String, Object?>;
    expect(json['v'], 1);
    expect(Progress.fromJson(json), p);
    (json['records'] as Map<String, Object?>)['word:spaceship'] = {
      'streak': 1,
      'days': [1],
      'lastSeen': 1,
      'reviewStep': 0,
      'due': null,
    };
    expect(Progress.fromJson(json), p);
    expect(Progress.fromJson({'v': 2}), const Progress());
  });
}
