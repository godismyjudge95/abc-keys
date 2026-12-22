import 'dart:math';

import 'package:abc_keys/game/clip.dart';
import 'package:abc_keys/game/game.dart';
import 'package:abc_keys/game/letter.dart';
import 'package:abc_keys/game/mode.dart';
import 'package:abc_keys/game/phonics.dart';
import 'package:abc_keys/game/progress.dart';
import 'package:flutter_test/flutter_test.dart' hide Retry;

late Random random;

const today = 20000;

Letter letter(String c) => Letter.of(c);

SpellWord word(String text) => spellWords.firstWhere((it) => it.word.text == text);

Learner child([Progress progress = const Progress()]) => Learner('child', progress, today);

extension on GameState {
  Transition on(GameEvent event) => reduce(this, event, random);

  Transition press(String c) => on(LetterPressed(letter(c)));

  GameState type(String keys) => keys.split('').fold(this, (state, c) => state.press(c).state);

  SoundsRound get sounds => round as SoundsRound;

  SpellRound get spell => round as SpellRound;
}

extension on Transition {
  List<Clip> played() => [for (final effect in effects.whereType<Play>()) ...effect.clips];

  Progress? saved() => effects.whereType<SaveProgress>().singleOrNull?.progress;
}

GameState playing(Round round, [Progress progress = const Progress()]) =>
    GameState(round, const Phrases(), learner: child(progress));

Grapheme sound(String text) => Grapheme.of(text);

/// A Sounds round on [queue], one letter each, whose first letter the child has seen before.
GameState sounds(String queue, {Progress progress = const Progress()}) => soundsOf(queue.split(''), progress: progress);

/// A Sounds round on [queue], whose first spelling the child has seen before.
GameState soundsOf(List<String> queue, {Progress progress = const Progress()}) {
  final graphemes = queue.map(sound).toList();
  return playing(
    SoundsRound(graphemes, ask: AskSound.find),
    progress.answered(SoundItem(graphemes.first), today - 1, firstTry: false, missed: false),
  );
}

void main() {
  setUp(() => random = Random(42));

  group('choosing who plays', () {
    final start = welcome(Hello.pickAGame);

    test('Sounds and Spell with no child chosen ask who is playing, and keys do nothing meanwhile', () {
      for (final mode in [Mode.sounds, Mode.spell]) {
        final t = start.on(ModeChosen(mode));
        expect(t.state.phase, ChoosingLearner(mode));
        expect(t.played(), [Line.whoIsPlaying]);
        final pressed = t.state.press('s');
        expect(pressed.state, t.state);
        expect(pressed.effects, isEmpty);
        expect(t.state.on(const Repeat()).played(), [Line.whoIsPlaying]);
      }
    });

    test('picking a child starts the mode with its intro, and the child stays for the session', () {
      final t = start.on(const ModeChosen(Mode.sounds)).state.on(LearnerChosen(child()));
      expect(t.state.phase, isA<Playing>());
      expect(t.state.round, isA<SoundsRound>());
      expect(t.state.learner, child());
      expect(t.played().first, const ModeIntro(Mode.sounds));
      final again = t.state.on(const ModeChosen(Mode.spell));
      expect(again.state.round, isA<SpellRound>());
      expect(again.state.learner, child());
    });

    test('the animal on the game screen asks again; a child chosen elsewhere is only remembered', () {
      final game = start.on(LearnerChosen(child())).state;
      expect(game.phase, isA<Welcome>());
      expect(game.learner, child());
      final spelling = game.on(const ModeChosen(Mode.spell)).state;
      final asking = spelling.on(const ChangeLearner());
      expect(asking.state.phase, const ChoosingLearner(Mode.spell));
      expect(asking.played(), [Line.whoIsPlaying]);
      expect(game.on(const LearnerRemoved()).state.learner, isNull);
    });

    test('the other modes need no child', () {
      for (final mode in [Mode.explore, Mode.findIt, Mode.abcOrder, Mode.picture]) {
        expect(start.on(ModeChosen(mode)).state.phase, isA<Playing>());
      }
    });
  });

  group('Sounds', () {
    test('a new child meets s or a first: the card shows it and Owlivia says what it says', () {
      final t = welcome(Hello.pickAGame).copyWith(learner: child()).on(const ModeChosen(Mode.sounds));
      final round = t.state.sounds;
      final first = round.target!;
      expect([sound('s'), sound('a')], contains(first));
      expect(round.isNew, isTrue);
      expect(t.played(), [
        const ModeIntro(Mode.sounds),
        Line.newLetter,
        LetterSays(first.letters.single),
        first.phoneme,
        round.ask,
        first.phoneme,
      ]);
    });

    test('a letter seen before is asked by its sound only', () {
      final state = sounds('mats');
      expect(state.on(const Repeat()).played(), [AskSound.find, Phoneme.m]);
    });

    test('a right answer says the letter, its sound and its word, shows the word and saves progress', () {
      final t = sounds('mats').press('m');
      expect(t.state.phase, isA<Settling>());
      expect(t.state.shown, letter('m').grapheme);
      expect(t.state.pictured, const Word('map'));
      final played = t.played();
      expect(played.sublist(0, 4), [LetterSays(letter('m')), Phoneme.m, const SayWord(Word('map')), Tone.chime]);
      expect(played.last, isA<Praise>());
      expect(t.state.sounds.index, 1);
      expect(t.saved()!.records[SoundItem(sound('m'))]!.streak, 1, reason: 'first try');
      expect(t.state.learner!.progress, t.saved());
    });

    test('C and K both answer /k/, and the child hears the letter they pressed', () {
      final t = sounds('csat').press('k');
      expect(t.played().sublist(0, 3), [LetterSays(letter('k')), Phoneme.k, const SayWord(Word('kite'))]);
      expect(t.state.sounds.index, 1);
    });

    test('the first showing of a new letter counts as seen, not as first try', () {
      final t = playing(SoundsRound([sound('s'), sound('a')], isNew: true)).press('s');
      final record = t.saved()!.records[SoundItem(sound('s'))]!;
      expect((record.streak, record.lastSeen), (0, today));
    });

    test('a wrong press says what that letter says, shows more of the keyboard, and the letter comes back later', () {
      final wrong = sounds('matsp').press('t');
      expect(wrong.played().sublist(0, 3), [LetterSays(letter('t')), Phoneme.t, Tone.boop]);
      expect(wrong.played().last, isA<Retry>());
      expect(wrong.state.phase, isA<Settling>());
      expect(wrong.state.round.hint, Hint(letter('m'), HintLevel.area));
      final right = wrong.state.press('m');
      expect(right.state.phase, isA<Settling>(), reason: 'the target after a miss counts at once');
      expect(right.state.sounds.queue.map((it) => it.text).join(), 'matmsp');
      expect(right.saved()!.records[SoundItem(sound('m'))]!.streak, 0);
    });

    test('the last letter makes a party with as many stars as letters asked, and play again picks a new lesson', () {
      var state = sounds('ma');
      state = state.press('m').state.on(const Settled()).state;
      final t = state.press('a');
      expect(t.state.phase, isA<Celebrating>());
      expect(t.effects, contains(const Celebrate()));
      expect(t.saved(), isNotNull);
      expect((t.state.sounds.index, t.state.sounds.queue.length), (2, 2));
      final again = t.state.on(const CelebrationFinished()).state.on(const PlayAgain()).state;
      expect(again.sounds.queue.length, lessonLength);
      expect(again.sounds.index, 0);
    });
  });

  group('Spell', () {
    test('asks for the first word, and each filled box says its sound', () {
      final start = welcome(Hello.pickAGame).copyWith(learner: child()).on(const ModeChosen(Mode.spell));
      final first = start.state.spell.word;
      expect(first.unit, lessThanOrEqualTo(3));
      expect(start.played(), [const ModeIntro(Mode.spell), AskSpell(first.word)]);
      final box = first.boxes.first;
      expect(box.letters, hasLength(1), reason: 'every open word starts with a one-letter box');
      final m = start.state.on(LetterPressed(box.letters.single));
      expect(m.state.phase, isA<Playing>());
      expect(m.played(), [box.phoneme]);
      expect(m.effects, contains(const WatchIdle()));
      expect(m.state.spell.typed, 1);
    });

    test('a two-letter box fills on its second key and says one sound', () {
      final state = playing(SpellRound([word('duck'), word('map')])).type('du');
      final c = state.press('c');
      expect(c.played(), isEmpty);
      expect(c.state.spell.box, word('duck').boxes.last);
      final k = c.state.press('k');
      expect(k.played().sublist(0, 4), [Phoneme.d, Phoneme.u, Phoneme.k, const SayWord(Word('duck'))]);
    });

    test('a done word says every sound and the word, saves, and stays until the quiet', () {
      final t = playing(SpellRound([word('map'), word('cat')])).type('ma').press('p');
      expect(t.state.spell.done, isTrue);
      expect(t.state.phase, isA<Settling>());
      expect(t.played().sublist(0, 5), [Phoneme.m, Phoneme.a, Phoneme.p, const SayWord(Word('map')), Tone.chime]);
      expect(t.played().last, isA<Praise>());
      expect(t.saved()!.records[WordItem(word('map'))]!.streak, 1);
      expect(t.state.press('c').effects, [const Settle()], reason: 'the next word is not asked yet');
      final next = t.state.on(const Settled());
      expect(next.state.spell.word, word('cat'));
      expect(next.played(), [const AskSpell(Word('cat'))]);
    });

    test('a wrong key says the word and the sound of the box, shows more of the keyboard, and the word comes back', () {
      final wrong = playing(SpellRound([word('map'), word('cat'), word('dog'), word('pig')])).type('m').press('o');
      expect(wrong.played(), [Tone.boop, const SayWord(Word('map')), Phoneme.a]);
      expect(wrong.effects, contains(const React(Reaction.wrong)));
      expect(wrong.state.phase, isA<Settling>());
      expect(wrong.state.round.hint, Hint(letter('a'), HintLevel.area));
      final a = wrong.state.press('a');
      expect(a.state.phase, isA<Playing>(), reason: 'a right key counts at once, also while settling');
      expect(a.state.round.hint, isNull, reason: 'the next box starts with no help');
      final done = a.state.press('p');
      expect(done.state.spell.queue.map((it) => it.word.text), ['map', 'cat', 'dog', 'map', 'pig']);
      expect(done.saved()!.records[WordItem(word('map'))]!.streak, 0);
    });

    test('the last word makes a party', () {
      final t = playing(SpellRound([word('ox')])).type('o').press('x');
      expect(t.state.phase, isA<Celebrating>());
      expect(t.played().sublist(0, 3), [Phoneme.o, Phoneme.ks, const SayWord(Word('ox'))]);
      expect(t.played()[3], Tone.fanfare);
      expect(t.saved(), isNotNull);
    });

    test('waiting shows the keyboard hint, and a word typed with it is not first try', () {
      final waited = playing(SpellRound([word('map'), word('cat')])).on(const Idle()).state;
      expect(waited.round.hint, Hint(letter('m'), HintLevel.area));
      final done = waited.type('ma').press('p');
      final record = done.saved()!.records[WordItem(word('map'))]!;
      expect((record.streak, record.lastSeen), (0, today));
    });
  });
}
