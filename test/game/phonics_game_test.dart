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
    test('a new child meets s or a first: the card teaches it with its picture, then asks with only "?"', () {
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
        SayWord(first.keyWord),
        round.ask,
        first.phoneme,
      ]);
      expect((t.state.shown, t.state.pictured), (first, first.keyWord), reason: 'taught all at once');
      final teaching = t.state.on(const ClipStarted(Line.newLetter)).state;
      expect(
        (teaching.shown, teaching.pictured),
        (first, first.keyWord),
        reason: 'the teaching stays while it is said',
      );
      final asking = teaching.on(ClipStarted(round.ask)).state;
      expect((asking.shown, asking.pictured), (null, null), reason: 'the letter and its picture would give it away');
    });

    test('a letter seen before is asked with nothing on the card', () {
      final asking = sounds('mats').on(const Repeat()).state;
      expect((asking.shown, asking.pictured), (null, null));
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

  group('Sounds with two-letter spellings', () {
    test('a new one is introduced as a new letter, "S... H says shh", and asked with "Which letters say"', () {
      final round = SoundsRound([sound('sh'), sound('a')], isNew: true, ask: AskSound.which);
      expect(playing(round).on(const Repeat()).played(), [
        Line.newLetter,
        LetterName(letter('s')),
        LetterSays(letter('h')),
        Phoneme.sh,
        const SayWord(Word('ship')),
        Line.whichLettersSay,
        Phoneme.sh,
      ]);
    });

    test('the first key shows on the card, plays nothing and waits; the hint moves to the next key', () {
      final t = soundsOf(['sh', 'a']).press('s');
      expect(t.state.phase, isA<Playing>());
      expect(t.played(), isEmpty);
      expect(t.effects, [const React(Reaction.pressed), const WatchIdle()]);
      expect((t.state.sounds.typed, t.state.sounds.next, t.state.shown), (1, letter('h'), null));
      expect(t.state.sounds.index, 0);
      final waited = t.state.on(const Idle()).state;
      expect(waited.round.hint, Hint(letter('h'), HintLevel.area));
    });

    test('S then H is right: "S, H says shh. Ship!", with the ship and progress for sh', () {
      final t = soundsOf(['sh', 'a']).type('s').press('h');
      expect(t.state.phase, isA<Settling>());
      expect(t.state.shown, sound('sh'));
      expect(t.state.pictured, const Word('ship'));
      final played = t.played();
      expect(played.sublist(0, 5), [
        LetterName(letter('s')),
        LetterSays(letter('h')),
        Phoneme.sh,
        const SayWord(Word('ship')),
        Tone.chime,
      ]);
      expect(played.last, isA<Praise>());
      expect(t.state.sounds.index, 1);
      expect(t.saved()!.records[SoundItem(sound('sh'))]!.streak, 1);
    });

    test('each has its own key word picture', () {
      for (final (text, word) in [('sh', 'ship'), ('ch', 'chick'), ('th', 'bath'), ('ng', 'ring')]) {
        expect(soundsOf([text, 'a']).type(text).pictured, Word(word), reason: text);
      }
    });

    test('S then T is a miss: it says T, boops, and the child starts the pair again', () {
      final t = soundsOf(['sh', 'a', 'm', 'p']).type('s').press('t');
      expect(t.played().sublist(0, 3), [LetterSays(letter('t')), Phoneme.t, Tone.boop]);
      expect(t.played().last, isA<Retry>());
      expect(t.effects, contains(const React(Reaction.wrong)));
      expect(t.state.phase, isA<Settling>());
      expect((t.state.sounds.typed, t.state.sounds.misses, t.state.shown), (0, 1, sound('t')));
      expect(t.state.round.hint, Hint(letter('s'), HintLevel.area));
    });

    test('H alone is a miss, though H is in sh', () {
      final t = soundsOf(['sh', 'a']).press('h');
      expect(t.played().sublist(0, 3), [LetterSays(letter('h')), Phoneme.h, Tone.boop]);
      expect((t.state.sounds.typed, t.state.sounds.misses), (0, 1));
    });

    test('after a miss, the heard first key counts while settling, and the pair then comes back later', () {
      final missed = soundsOf(['sh', 'a', 'm', 'p']).press('t').state;
      expect(missed.phase, isA<Settling>());
      final s = missed.press('s');
      expect(s.state.phase, isA<Playing>(), reason: 'the first key of a sound already heard');
      expect(s.state.sounds.typed, 1);
      expect(s.state.shown, isNull, reason: 'the card shows the first key, not the miss');
      final h = s.state.press('h');
      expect(h.state.sounds.queue.map((it) => it.text), ['sh', 'a', 'm', 'sh', 'p']);
      expect(h.saved()!.records[SoundItem(sound('sh'))]!.streak, 0);
      final fresh = soundsOf(['a', 'sh']).press('a').state;
      expect(fresh.press('s').effects, [const Settle()], reason: 'the next sound is not asked yet');
    });
  });

  group('Spell', () {
    test('asks for the word, sounds it out, says it, and asks for the first sound; a filled box asks for the next', () {
      final start = welcome(Hello.pickAGame).copyWith(learner: child()).on(const ModeChosen(Mode.spell));
      final first = start.state.spell.word;
      expect(first.unit, lessThanOrEqualTo(3));
      final box = first.boxes.first;
      expect(start.played(), [
        const ModeIntro(Mode.spell),
        AskSpell(first.word),
        for (final box in first.boxes) box.phoneme,
        SayWord(first.word),
        AskSound.which,
        box.phoneme,
      ]);
      expect(box.letters, hasLength(1), reason: 'every open word starts with a one-letter box');
      final m = start.state.on(LetterPressed(box.letters.single));
      expect(m.state.phase, isA<Playing>());
      expect(m.played(), [box.phoneme, AskSound.which, first.boxes[1].phoneme]);
      expect(m.effects, contains(const WatchIdle()));
      expect(m.state.spell.typed, 1);
    });

    test('a two-letter box fills on its second key and says one sound', () {
      final u = playing(SpellRound([word('duck'), word('map')])).type('d').press('u');
      expect(u.played(), [Phoneme.u, Line.whichLettersSay, Phoneme.k], reason: 'two letters make the next sound');
      final state = u.state;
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
      expect(next.played(), [
        const AskSpell(Word('cat')),
        Phoneme.k,
        Phoneme.a,
        Phoneme.t,
        const SayWord(Word('cat')),
        AskSound.which,
        Phoneme.k,
      ]);
    });

    test('a wrong key says what that letter says, shows more of the keyboard, and the word comes back', () {
      final wrong = playing(SpellRound([word('map'), word('cat'), word('dog'), word('pig')])).type('m').press('o');
      final played = wrong.played();
      expect(played.sublist(0, 3), [LetterSays(letter('o')), Phoneme.o, Tone.boop]);
      expect(played.last, isA<Retry>());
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

    test('after a miss the word is sounded out again; after two, Owlivia says which letter makes the sound', () {
      final once = playing(SpellRound([word('map'), word('cat')])).type('m').press('o').state;
      expect(once.on(const Settled()).played(), [
        const SayWord(Word('map')),
        Phoneme.m,
        Phoneme.a,
        Phoneme.p,
        AskSound.which,
        Phoneme.a,
      ]);
      final twice = once.on(const Settled()).state.press('o').state;
      expect(twice.on(const Settled()).played(), [
        const SayWord(Word('map')),
        Phoneme.m,
        Phoneme.a,
        Phoneme.p,
        LetterSays(letter('a')),
        Phoneme.a,
      ]);
      expect(twice.round.hint, Hint(letter('a'), HintLevel.key));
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

  group('Mashing and guessing', () {
    test('mashing does not answer or cut off the prompt; once it stops, a calm line comes before the prompt', () {
      final mashed = sounds('mats').on(const Mashing());
      expect(mashed.effects, [const Settle()], reason: 'no Play, so what is said goes on');
      expect(mashed.state.phase, const Settling(calm: true));
      expect(mashed.state.sounds.misses, 0, reason: 'a mash is not a miss');
      final again = mashed.state.on(const Mashing());
      expect(again.effects, [const Settle()], reason: 'more mashing starts the quiet again');
      final prompted = again.state.on(const Settled());
      final played = prompted.played();
      expect(played.first, isA<Calm>());
      expect(played.sublist(1), [AskSound.find, Phoneme.m]);
      expect(prompted.state.phase, isA<Playing>());
    });

    test('mashing on the menu, at a party or at "play again" does nothing', () {
      final menu = welcome(Hello.pickAGame);
      expect(menu.on(const Mashing()).state, menu);
      expect(menu.on(const Mashing()).effects, isEmpty);
    });

    test('a few keys while an answer is said are fine; more is guessing, and gets a calm line', () {
      var state = sounds('mats').press('q').state;
      for (var i = 0; i < guessPresses; i++) {
        state = state.press('z').state;
      }
      expect(state.phase, const Settling(presses: guessPresses));
      expect(state.on(const Settled()).played().first, isNot(isA<Calm>()));
      state = state.press('z').state;
      expect((state.phase as Settling).calm, isTrue);
      expect(state.on(const Settled()).played().first, isA<Calm>());
    });

    test('only the first key after a miss can answer early; a guesser must wait for the question', () {
      final missed = sounds('mats').press('q').state;
      expect(missed.press('m').state.sounds.index, 1, reason: 'the first key, if right, still counts');
      final guessing = missed.press('z').state.press('m');
      expect(guessing.state.sounds.index, 0, reason: 'a right key after other guesses does not count');
      expect(guessing.state.phase, isA<Settling>());
    });
  });
}
