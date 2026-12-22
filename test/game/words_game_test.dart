import 'dart:math';

import 'package:abc_keys/game/clip.dart';
import 'package:abc_keys/game/families.dart';
import 'package:abc_keys/game/game.dart';
import 'package:abc_keys/game/letter.dart';
import 'package:abc_keys/game/mode.dart';
import 'package:abc_keys/game/phonics.dart';
import 'package:abc_keys/game/progress.dart';
import 'package:flutter_test/flutter_test.dart' hide Retry;

late Random random;

const today = 20000;

SpellWord word(String text) => spellWords.firstWhere((it) => it.word.text == text);

List<SpellWord> words(String texts) => texts.split(' ').map(word).toList();

Learner child([Progress progress = const Progress()]) => Learner('child', progress, today);

Family family(String ending) => families.firstWhere((it) => it.ending == ending);

List<Clip> sounds(String text) => [for (final c in text.split('')) Letter.of(c).phoneme];

extension on GameState {
  Transition on(GameEvent event) => reduce(this, event, random);

  Transition pick(int index) => on(ChoicePicked(index));

  Transition press(String c) => on(LetterPressed(Letter.of(c)));

  WordsRound get words => round as WordsRound;

  FamiliesRound get families => round as FamiliesRound;
}

extension on Transition {
  List<Clip> played() => [for (final effect in effects.whereType<Play>()) ...effect.clips];

  Progress? saved() => effects.whereType<SaveProgress>().singleOrNull?.progress;
}

/// cat, then dog; cat's pictures are hat, cat and rat, so 2 is right.
GameState wordsGame({WordsForm form = WordsForm.listen}) => GameState(
  WordsRound(words('cat dog'), choices: words('hat cat rat'), form: form),
  const Phrases(),
  learner: child(),
);

GameState familiesGame([String ending = 'at']) =>
    GameState(FamiliesRound(family(ending)), const Phrases(), learner: child());

void main() {
  setUp(() => random = Random(42));

  group('Words', () {
    test('starts with its intro and a question with three different pictures, the word among them', () {
      final t = welcome(Hello.pickAGame).copyWith(learner: child()).on(const ModeChosen(Mode.words));
      final round = t.state.words;
      expect(round.choices.length, 3);
      expect(round.choices.toSet().length, 3);
      expect(round.choices, contains(round.word));
      expect(round.form, WordsForm.listen, reason: 'a new child knows no sounds yet');
      expect(t.played(), [
        const ModeIntro(Mode.words),
        WordsAsk.listen,
        for (final box in round.word.boxes) box.phoneme,
      ]);
    });

    test('a listen question says the word sound by sound; a read question says only its question', () {
      expect(wordsGame().on(const Repeat()).played(), [WordsAsk.listen, ...sounds('kat').map((it) => it)]);
      expect(wordsGame(form: WordsForm.read).on(const Repeat()).played(), [WordsAsk.read]);
    });

    test('a child who knows the sounds of the word reads it', () {
      final level4 = welcome(Hello.pickAGame).copyWith(learner: child(const Progress(manualUnit: 4)));
      final round = level4.on(const ModeChosen(Mode.words)).state.words;
      expect(round.form, WordsForm.of(round.word, const Progress(manualUnit: 4)));
      expect(round.form, WordsForm.read, reason: 'the first eight words use units 1 to 3 only');
    });

    test('letters do nothing, while playing or settling', () {
      final game = wordsGame();
      final pressed = game.press('c');
      expect(pressed.state, game);
      expect(pressed.effects, isEmpty);
      final settling = game.pick(0).state;
      final again = settling.press('c');
      expect(again.state, settling);
      expect(again.effects, isEmpty);
    });

    test('the right picture says the sounds, then the word, chimes and praises, stores a read answer and settles', () {
      final t = wordsGame().pick(1);
      final played = t.played();
      expect(played.sublist(0, 5), [...sounds('kat'), SayWord(word('cat').word), Tone.chime]);
      expect(played.last, isA<Praise>());
      expect(t.effects, containsAll([const React(Reaction.correct), const Settle()]));
      expect(t.state.phase, isA<Settling>());
      expect(t.state.words.done, isTrue);
      final progress = t.saved()!;
      expect(progress.records[ReadItem(word('cat'))]?.streak, 1);
      expect(progress.records[WordItem(word('cat'))], isNull, reason: 'reading is not spelling');
      expect(t.state.learner?.progress, progress);

      final next = t.state.on(const Settled());
      expect(next.state.words.word, word('dog'));
      expect(next.state.words.index, 1);
      expect(next.state.words.choices, contains(word('dog')));
      expect(next.played().first, WordsAsk.listen);
    });

    test('a wrong picture shakes, says what it is, and the question comes again after the quiet', () {
      final t = wordsGame().pick(0);
      expect(t.played().length, 3);
      expect(t.played().sublist(0, 2), [SayWord(word('hat').word), Tone.boop]);
      expect(t.played()[2], isA<Retry>());
      expect(t.effects, contains(const React(Reaction.wrong)));
      expect(t.state.words.picked, word('hat'));
      expect(t.state.words.misses, 1);
      expect(t.saved(), isNull);
      expect(t.state.on(const Settled()).played(), [WordsAsk.listen, ...sounds('kat')]);
    });

    test('the second miss also sounds the word out, which in the read form is the help', () {
      final once = wordsGame(form: WordsForm.read).pick(0).state.on(const Settled()).state;
      final twice = once.pick(2);
      expect(twice.played().sublist(0, 2), [SayWord(word('rat').word), Tone.boop]);
      expect(twice.played().sublist(3), sounds('kat'));
      expect(twice.state.words.misses, 2);
    });

    test('a word found after a miss is not a first try, and comes back later in the lesson', () {
      final missed = wordsGame().pick(0).state;
      final t = missed.pick(1);
      expect(t.state.phase, isA<Settling>(), reason: 'the right picture counts even in the quiet after a miss');
      expect(t.saved()!.records[ReadItem(word('cat'))]?.streak, 0);
      expect(t.state.words.queue, words('cat dog cat'));
    });

    test('in the quiet after a right answer, picks count for nothing', () {
      final settling = wordsGame().pick(1).state;
      final t = settling.pick(1);
      expect(t.state, settling);
      expect(t.effects, [const Settle()]);
    });

    test('a number with no picture does nothing', () {
      final game = wordsGame();
      final t = game.pick(5);
      expect(t.state, game);
      expect(t.effects, isEmpty);
    });

    test('the last word starts a party with the sounds and the word, then a number key plays again', () {
      final last = GameState(
        WordsRound(words('cat'), choices: words('hat cat rat'), form: WordsForm.listen),
        const Phrases(),
        learner: child(),
      );
      final t = last.pick(1);
      expect(t.state.phase, isA<Celebrating>());
      expect(t.played().sublist(0, 5), [...sounds('kat'), SayWord(word('cat').word), Tone.fanfare]);
      expect(t.played().last, isA<Party>());
      expect(t.saved(), isNotNull);
      final asking = t.state.on(const CelebrationFinished()).state;
      expect(asking.phase, isA<AskingToPlayAgain>());
      final again = asking.pick(0);
      expect(again.state.phase, isA<Playing>());
      expect(again.state.words.index, 0);
      expect(again.state.words.done, isFalse);
    });

    test('numbers do nothing in the other modes', () {
      final finding = welcome(Hello.pickAGame).on(const ModeChosen(Mode.findIt)).state;
      expect(finding.pick(0).effects, isEmpty);
      expect(familiesGame().pick(0).effects, isEmpty);
    });

    test('a wait with no pick shows no hint', () {
      final game = wordsGame();
      expect(game.round.hint, isNull);
      expect(game.on(const Idle()).state, game);
    });
  });

  group('Families', () {
    test('starts with its intro and asks for words with the ending, sound by sound', () {
      final t = welcome(Hello.pickAGame).copyWith(learner: child()).on(const ModeChosen(Mode.families));
      final round = t.state.families;
      expect(familiesFor(firstUnit), contains(round.family));
      expect(round.found, isEmpty);
      expect(t.played(), [
        const ModeIntro(Mode.families),
        Line.familiesAsk,
        for (final it in round.family.rime) it.phoneme,
      ]);
    });

    test('a letter that makes a new word fills the box, says its sounds and the word, and lights its picture', () {
      final t = familiesGame().press('h');
      expect(t.played(), [Phoneme.h, ...sounds('at'), SayWord(const Word('hat')), Tone.chime]);
      expect(t.effects, contains(const React(Reaction.correct)));
      expect(t.state.families.found, [const Word('hat')]);
      expect(t.state.families.typed, Letter.h);
      expect(t.state.phase, isA<Settling>());
      final next = t.state.on(const Settled());
      expect(next.state.families.typed, isNull, reason: 'the box clears for the next word');
      expect(next.played(), [Line.familiesAsk, ...sounds('at')]);
    });

    test('c makes cat with the /k/ sound', () {
      expect(familiesGame().press('c').played().first, Phoneme.k);
    });

    test('a word found before is said again, with no miss', () {
      final found = familiesGame().press('h').state.on(const Settled()).state;
      final t = found.press('h');
      expect(t.played(), [SayWord(const Word('hat'))]);
      expect(t.state.families.found, [const Word('hat')]);
      expect(t.state.families.misses, 0);
    });

    test('a letter that makes no word says its sound, boops and asks to try again', () {
      final t = familiesGame().press('z');
      expect(t.played().sublist(0, 2), [Phoneme.z, Tone.boop]);
      expect(t.played()[2], isA<Retry>());
      expect(t.effects, contains(const React(Reaction.wrong)));
      expect(t.state.families.misses, 1);
      expect(t.state.families.found, isEmpty);
    });

    test('after two misses or a wait, the hint shows the key of a word not found yet', () {
      var game = familiesGame().press('h').state.on(const Settled()).state;
      expect(game.round.hint, isNull);
      game = game.press('z').state.on(const Settled()).state;
      expect(game.round.hint, isNull);
      game = game.press('z').state;
      expect(game.round.hint, const Hint(Letter.c, HintLevel.key));
      final waited = familiesGame().on(const Idle()).state;
      expect(waited.round.hint, const Hint(Letter.c, HintLevel.key));
    });

    test('after a miss, a new word counts in the quiet; a found word made again resets nothing', () {
      final missed = familiesGame().press('z').state;
      final t = missed.press('b');
      expect(t.state.families.found, [const Word('bat')]);
      expect(t.state.families.misses, 0);
    });

    test('the last word starts a party; playing again gives another family', () {
      var game = familiesGame('en');
      game = game.press('p').state.on(const Settled()).state;
      game = game.press('t').state.on(const Settled()).state;
      final t = game.press('h');
      expect(t.state.phase, isA<Celebrating>());
      expect(t.played().sublist(0, 5), [Phoneme.h, ...sounds('en'), SayWord(const Word('hen')), Tone.fanfare]);
      expect(t.played().last, isA<Party>());
      final again = t.state.on(const CelebrationFinished()).state.on(const PlayAgain()).state;
      expect(again.families.family, isNot(family('en')));
      expect(again.families.found, isEmpty);
    });
  });
}
