import 'dart:math';

import 'package:abc_keys/game/clip.dart';
import 'package:abc_keys/game/game.dart';
import 'package:abc_keys/game/letter.dart';
import 'package:abc_keys/game/mode.dart';
import 'package:abc_keys/game/phonics.dart';
import 'package:abc_keys/game/progress.dart';
import 'package:flutter_test/flutter_test.dart' hide Retry;

late Random random;

Letter letter(String c) => Letter.of(c);

final startScreen = welcome(Hello.chooseAGame);

/// The letters from [from] to [to], both included.
List<Letter> span(String from, String to) => Letter.values.sublist(letter(from).index, letter(to).index + 1);

extension on GameState {
  Transition on(GameEvent event) => reduce(this, event, random);

  Transition press(String c) => on(LetterPressed(letter(c)));

  /// Presses [c], then goes quiet until the app says the next prompt.
  GameState answer(String c) => press(c).state.on(const Settled()).state;

  FindItRound get findIt => round as FindItRound;

  AbcOrderRound get abc => round as AbcOrderRound;

  Letter get sought => switch (round) {
    FindItRound(:final target) => target,
    AbcOrderRound(:final next) => next!,
    _ => throw StateError('only for Find and A to Z'),
  };

  GameState playAgain() => on(const CelebrationFinished()).state.on(const PlayAgain()).state;

  String otherThanTarget() => findIt.target == Letter.a ? 'B' : 'A';
}

extension on Transition {
  List<Clip> played() => [for (final effect in effects.whereType<Play>()) ...effect.clips];
}

GameState start(Mode mode) => startScreen.on(ModeChosen(mode)).state;

GameState askingToPlayAgain(Mode mode) {
  var state = start(mode);
  for (var i = 0; i < starsPerParty; i++) {
    state = state.answer(state.findIt.target.char);
  }
  return state.on(const CelebrationFinished()).state;
}

/// The event changed nothing: the same state and no effects.
void expectNoChange(Transition t, GameState state, {String? reason}) {
  expect(t.state, state, reason: reason);
  expect(t.effects, isEmpty, reason: reason);
}

void expectWrongPressPlays(Transition t, String pressed) {
  final played = t.played();
  expect(played.length > 2 ? played[2] : null, isA<Retry>(), reason: '$played');
  expect(played, [LetterName(letter(pressed)), Tone.boop, played[2]]);
}

void main() {
  setUp(() => random = Random(42));

  test('the start screen says its greeting again on space or enter', () {
    final t = startScreen.on(const Repeat());

    expect(t.state, startScreen);
    expect(t.played(), [Hello.chooseAGame]);
  });

  test('a letter on the start screen starts Play and says only that letter', () {
    final t = startScreen.press('M');

    expect(t.state.phase, isA<Playing>());
    expect(t.state.round, const ExploreRound(1));
    expect(t.state.shown, letter('M').grapheme);
    expect(t.played(), [LetterName(letter('M'))]);
  });

  test('a mode button on the start screen starts that mode with its intro', () {
    final withChild = startScreen.copyWith(learner: const Learner('child', Progress(), 1));
    for (final mode in Mode.values) {
      final t = withChild.on(ModeChosen(mode));

      expect(t.state.phase, isA<Playing>());
      expect(t.state.round.mode, mode);
      expect(t.played().first, ModeIntro(mode));
    }
  });

  test('the start screen ignores the play again button and a late celebration end', () {
    for (final event in [const PlayAgain(), const CelebrationFinished()]) {
      expectNoChange(startScreen.on(event), startScreen);
    }
  });

  test('the menu button from any phase of a round goes to the start screen with a greeting, keeps the child, and late waits do '
      'nothing there', () {
    const child = Learner('child', Progress(), 1);
    final finding = start(Mode.findIt).copyWith(learner: child);
    final settling = finding.press(finding.otherThanTarget()).state;
    final party = askingToPlayAgain(Mode.findIt).copyWith(phase: const Celebrating());
    final choosing = start(Mode.sounds);
    for (final state in [finding, settling, party, askingToPlayAgain(Mode.picture), choosing]) {
      final t = state.on(const BackToMenu());
      final hello = (t.state.phase as Welcome).hello;

      expect(t.state.round, const ExploreRound());
      expect(t.state.shown, isNull);
      expect(t.state.learner, state.learner);
      expect(t.state.phrases, state.phrases);
      expect(t.effects, [
        Play([hello]),
      ]);
      for (final event in [const Settled(), const Idle(), const CelebrationFinished()]) {
        expectNoChange(t.state.on(event), t.state, reason: '$event');
      }
    }
  });

  test('the next greeting is never the last one, and every greeting comes up', () {
    for (final last in [...Hello.values, null]) {
      final greetings = {for (var i = 0; i < 60; i++) nextHello(last, random)};

      expect(greetings, Hello.values.toSet()..remove(last));
    }
  });

  test('explore says and shows the pressed letter', () {
    final t = start(Mode.explore).press('K');

    expect(t.state.shown, letter('K').grapheme);
    expect(t.played(), [LetterName(letter('K'))]);
    expect(t.state.phase, isA<Playing>());
  });

  test('explore celebrates on the fifteenth press', () {
    var state = start(Mode.explore);
    for (var i = 0; i < 14; i++) {
      final t = state.press('Q');
      expect(t.state.phase, isA<Playing>());
      state = t.state;
    }

    final t = state.press('Q');

    expect(t.state.phase, isA<Celebrating>());
    expect(t.effects, contains(const Celebrate()));
    expect(t.played().any((it) => it is Party), isTrue);

    final after = t.state.on(const CelebrationFinished());

    expect(after.state.phase, isA<Playing>());
    expect(after.played(), isEmpty);
  });

  test('find it starts by asking for the target', () {
    final t = startScreen.on(const ModeChosen(Mode.findIt));

    expect(t.played(), [const ModeIntro(Mode.findIt), FindLetter(t.state.findIt.target)]);
  });

  test('find it correct press earns a star, praises, and asks for a different letter once the child is quiet', () {
    final state = start(Mode.findIt);
    final target = state.findIt.target;

    final t = state.press(target.char);

    expect(t.state.findIt.stars, 1);
    expect(t.state.shown, target.grapheme);
    expect(t.state.findIt.target, isNot(target));
    final played = t.played();
    expect(played.length, 3);
    expect(played[0], LetterName(target));
    expect(played[1], Tone.chime);
    expect(played[2], isA<Praise>());
    expect(t.effects, contains(const React(Reaction.correct)));

    final settled = t.state.on(const Settled());

    expect(settled.state.phase, isA<Playing>());
    expect(settled.played(), [FindLetter(t.state.findIt.target)]);
  });

  test('find it fifth correct press celebrates, then asks to play again with the stars still shown', () {
    var state = start(Mode.findIt);
    for (var i = 0; i < 4; i++) {
      state = state.answer(state.findIt.target.char);
    }
    final lastTarget = state.findIt.target;

    final party = state.press(lastTarget.char);

    expect(party.state.phase, isA<Celebrating>());
    expect(party.state.findIt.stars, 5);
    expect(party.effects, contains(const Celebrate()));

    final after = party.state.on(const CelebrationFinished());

    expect(after.state.phase, isA<AskingToPlayAgain>());
    expect(after.state.findIt.stars, 5);
    final played = after.played();
    expect(played.length, 1);
    expect(played[0], isA<Again>(), reason: '$played');
  });

  test('while asking to play again, a letter starts a new round and is not an answer', () {
    final asking = askingToPlayAgain(Mode.findIt);
    final lastTarget = asking.findIt.target;

    for (final l in Letter.values) {
      final t = asking.press(l.char);

      expect(t.state.phase, isA<Playing>());
      expect(t.state.findIt.stars, 0);
      expect(t.state.findIt.misses, 0);
      expect(t.state.shown, isNull);
      expect(t.state.findIt.target, isNot(lastTarget));
      final played = t.played();
      expect(played[0], isA<Start>(), reason: '$played');
      expect(played, [played[0], FindLetter(t.state.findIt.target)]);
      expect(t.effects.whereType<React>(), [const React(Reaction.start)]);
    }
  });

  test('while asking to play again, space, enter and the button start a new round', () {
    final asking = askingToPlayAgain(Mode.picture);

    for (final event in [const Repeat(), const PlayAgain()]) {
      final t = asking.on(event);

      expect(t.state.phase, isA<Playing>());
      expect(t.state.findIt.stars, 0);
      expect(t.state.pictured, t.state.findIt.target.word);
      final played = t.played();
      expect(played[0], isA<Start>(), reason: '$played');
      expect(played, [played[0], AskWord(t.state.findIt.target.word)]);
    }
  });

  test('the play again button does nothing while playing or celebrating', () {
    final playing = start(Mode.findIt);
    var celebrating = playing;
    for (var i = 0; i < 5; i++) {
      celebrating = celebrating.answer(celebrating.findIt.target.char);
    }

    for (final state in [playing, celebrating]) {
      expectNoChange(state.on(const PlayAgain()), state);
    }
  });

  test('play again asks with every question and starts with every start phrase over time', () {
    final asked = <Clip>{};
    final started = <Clip>{};
    var state = askingToPlayAgain(Mode.findIt);
    for (var i = 0; i < 40; i++) {
      final t = state.on(const PlayAgain());
      started.add(t.played()[0]);
      state = t.state;
      for (var j = 0; j < 5; j++) {
        state = state.answer(state.findIt.target.char);
      }
      final ask = state.on(const CelebrationFinished());
      asked.addAll(ask.played());
      state = ask.state;
    }

    expect(asked, Again.values.toSet());
    expect(started, Start.values.toSet());
  });

  test('praise says all thirteen phrases before any repeats, and never one twice in a row', () {
    var state = start(Mode.findIt);
    final praises = <Clip>[];
    while (praises.length < 13 * 6) {
      final t = state.press(state.findIt.target.char);
      praises.addAll(t.played().whereType<Praise>());
      state = t.state.on(const Settled()).state;
      if (state.phase is Celebrating) state = state.playAgain();
    }

    expect(Praise.values.length, 13);
    for (var i = 0; i < praises.length; i += 13) {
      expect(praises.sublist(i, min(i + 13, praises.length)).toSet(), Praise.values.toSet());
    }
    for (var i = 1; i < praises.length; i++) {
      expect(praises[i], isNot(praises[i - 1]));
    }
  });

  test('party lines say all four before any repeats, and never one twice in a row, across modes', () {
    var state = start(Mode.findIt);
    final lines = <Clip>[];
    for (var i = 0; i < 4 * 6; i++) {
      if (i % 3 == 0) state = state.on(ModeChosen(i.isEven ? Mode.picture : Mode.findIt)).state;
      for (var j = 0; j < 5; j++) {
        final t = state.press(state.findIt.target.char);
        lines.addAll(t.played().whereType<Party>());
        state = t.state.on(const Settled()).state;
      }
      state = state.playAgain();
    }

    expect(Party.values.length, 4);
    for (var i = 0; i < lines.length; i += 4) {
      expect(lines.sublist(i, min(i + 4, lines.length)).toSet(), Party.values.toSet());
    }
    for (var i = 1; i < lines.length; i++) {
      expect(lines[i], isNot(lines[i - 1]));
    }
  });

  test('find it wrong press keeps stars, says the letter, says try again, and asks again once the child is quiet', () {
    var state = start(Mode.findIt);
    state = state.answer(state.findIt.target.char);
    final target = state.findIt.target;
    final wrong = state.otherThanTarget();

    final t = state.press(wrong);

    expect(t.state.findIt.stars, 1);
    expect(t.state.findIt.target, target);
    expect(t.state.findIt.misses, 1);
    expect(t.state.shown, letter(wrong).grapheme);
    expectWrongPressPlays(t, wrong);
    expect(t.effects, contains(const React(Reaction.wrong)));
    expect(t.state.on(const Settled()).played(), [FindLetter(target)]);
  });

  test('abc order starts by saying the goal, then asks for A', () {
    final t = startScreen.on(const ModeChosen(Mode.abcOrder));

    expect(t.played(), [const ModeIntro(Mode.abcOrder), FindLetter(letter('A'))]);
    expect(t.state.shown, isNull);
    expect(t.state.round.hint, isNull);
  });

  test('abc order says what each letter is for, chimes, and asks for the next one once the child is quiet', () {
    var state = start(Mode.abcOrder);
    for (final l in span('A', 'Y')) {
      final t = state.press(l.char);

      expect(t.played(), [IsFor(l.word), Tone.chime], reason: l.char);
      expect(t.effects, contains(const React(Reaction.correct)), reason: l.char);
      final settled = t.state.on(const Settled());
      expect(settled.played(), [FindLetter(Letter.values[l.index + 1])], reason: l.char);
      state = settled.state;
    }
  });

  test('abc order shows the found letter and its picture until the next prompt starts, then hides the next letter', () {
    expect(start(Mode.abcOrder).pictured, isNull);

    final found = start(Mode.abcOrder).press('A').state;
    expect(found.shown, letter('A').grapheme);
    expect(found.pictured, const Word('apple'));

    final settled = found.on(const ClipStarted(Tone.chime)).state.on(const Settled()).state;
    expect(settled.shown, letter('A').grapheme);
    expect(settled.pictured, const Word('apple'));

    final prompted = settled.on(ClipStarted(FindLetter(letter('B')))).state;
    expect(prompted.shown, isNull);
    expect(prompted.pictured, isNull);
    expect(prompted.round.hint, isNull);
  });

  test('abc order completes at Z and restarts at A', () {
    var state = start(Mode.abcOrder);
    for (final l in span('A', 'Y')) {
      state = state.answer(l.char);
      expect(state.phase, isA<Playing>());
    }

    final party = state.press('Z');

    expect(party.state.phase, isA<Celebrating>());
    expect(party.state.abc.done, 26);
    final played = party.played();
    expect(played.length > 2 ? played[2] : null, isA<Party>(), reason: '$played');
    expect(played, [const IsFor(Word('zebra')), Tone.fanfare, played[2]]);
    expect(party.state.pictured, const Word('zebra'));
    expect(party.effects, contains(const Celebrate()));

    final asking = party.state.on(const CelebrationFinished()).state;
    expect(asking.phase, isA<AskingToPlayAgain>());

    final again = asking.press('Q');

    expect(again.state.abc.next, letter('A'));
    expect(again.played().skip(1), [FindLetter(letter('A'))]);
  });

  test('abc order wrong press does not advance', () {
    final state = start(Mode.abcOrder).answer('A');

    final t = state.press('M');

    expect(t.state.abc.next, letter('B'));
    expect(t.state.pictured, isNull);
    expectWrongPressPlays(t, 'M');
    expect(t.state.on(const Settled()).played(), [FindLetter(letter('B'))]);
    expect(t.effects, contains(const React(Reaction.wrong)));
  });

  test('presses and repeats are ignored during a celebration', () {
    var state = start(Mode.abcOrder);
    for (final l in Letter.values) {
      state = state.answer(l.char);
    }

    for (final event in [LetterPressed(letter('K')), const Repeat()]) {
      final t = state.on(event);
      expect(t.state, state);
      expect(t.effects, isEmpty);
    }
  });

  test('choosing a mode during a celebration ends it', () {
    var state = start(Mode.abcOrder);
    for (final l in Letter.values) {
      state = state.answer(l.char);
    }

    final t = state.on(const ModeChosen(Mode.explore));

    expect(t.state.round, const ExploreRound());
    expect(t.state.phase, isA<Playing>());
    expect(t.state.shown, isNull);
    expect(t.played(), [const ModeIntro(Mode.explore)]);
  });

  test('a late celebration end while playing does nothing', () {
    final state = start(Mode.findIt);

    expectNoChange(state.on(const CelebrationFinished()), state);
  });

  test('every transition plays at most one sound sequence', () {
    var state = start(Mode.findIt);
    final events = <GameEvent>[
      const ModeChosen(Mode.findIt),
      for (final l in Letter.values) LetterPressed(l),
      const Repeat(),
      const ModeChosen(Mode.abcOrder),
      for (final l in Letter.values) ...[LetterPressed(l), const Settled()],
      const CelebrationFinished(),
    ];
    for (final event in events) {
      final t = state.on(event);
      expect(t.effects.whereType<Play>().length, lessThanOrEqualTo(1), reason: '$event');
      state = t.state;
    }
  });

  test('find it hides the target at the start', () {
    final state = start(Mode.findIt);

    expect(state.shown, isNull);
    expect(state.round.hint, isNull);
  });

  test('find it reveals the letter on a correct press', () {
    final state = start(Mode.findIt);
    final target = state.findIt.target;

    expect(state.press(target.char).state.shown, target.grapheme);
  });

  test('a wrong press shows the pressed letter until the prompt plays again', () {
    final state = start(Mode.findIt);
    final wrong = state.otherThanTarget();

    final pressed = state.press(wrong).state;
    expect(pressed.shown, letter(wrong).grapheme);

    final afterName = pressed.on(ClipStarted(LetterName(letter(wrong)))).state;
    expect(afterName.shown, letter(wrong).grapheme);

    final settled = afterName.on(const ClipStarted(Retry.oops)).state.on(const Settled()).state;
    expect(settled.shown, letter(wrong).grapheme);

    final prompted = settled.on(ClipStarted(FindLetter(state.findIt.target))).state;
    expect(prompted.shown, isNull);
    expect(prompted.round.hint?.revealed, isNull);
  });

  test('wrong presses pick each try again phrase over time', () {
    var state = start(Mode.findIt);
    final wrong = state.otherThanTarget();
    final retries = [
      for (var i = 0; i < 40; i++)
        () {
          final t = state.press(wrong);
          state = t.state.on(const Settled()).state;
          return t.played()[2];
        }(),
    ];

    expect(retries.toSet(), Retry.values.toSet());
  });

  test("find it glows the target's area, then its key, then shows the letter, and resets on a new target", () {
    var state = start(Mode.findIt);
    final target = state.findIt.target;

    final hints = [
      for (var i = 0; i < 3; i++)
        () {
          state = state.answer(state.otherThanTarget());
          return state.round.hint;
        }(),
    ];
    expect(hints, [Hint(target, HintLevel.area), Hint(target, HintLevel.key), Hint(target, HintLevel.letter)]);
    expect(state.round.hint?.revealed, target);

    state = state.answer(target.char);
    expect(state.round.hint, isNull);
    expect(state.findIt.misses, 0);
  });

  test('the first two hints keep the letter hidden', () {
    var state = start(Mode.findIt);
    for (var i = 0; i < 2; i++) {
      state = state.answer(state.otherThanTarget());
      expect(state.round.hint?.revealed, isNull);
    }
  });

  test("abc order glows the next letter's area, then its key, then shows it, and resets after it is found", () {
    var state = start(Mode.abcOrder).answer('A');
    final hints = [
      for (var i = 0; i < 3; i++)
        () {
          state = state.answer('X');
          return state.round.hint;
        }(),
    ];
    expect(hints.map((it) => it?.level), [HintLevel.area, HintLevel.key, HintLevel.letter]);
    expect(state.round.hint?.letter, letter('B'));

    state = state.answer('B');
    expect(state.round.hint, isNull);
  });

  test('repeat replays the current prompt', () {
    final state = start(Mode.findIt);

    expect(state.on(const Repeat()).played(), [FindLetter(state.findIt.target)]);
  });

  test("coming back mid-round says the round's prompt again, as repeat does", () {
    for (final mode in [Mode.findIt, Mode.picture, Mode.abcOrder]) {
      final state = start(mode);
      final t = state.on(const Resumed());

      expect(t.state, state);
      expect(t.played(), state.on(const Repeat()).played());
      expect(t.played(), isNotEmpty, reason: '$mode');
    }
  });

  test('coming back after a wrong press says the prompt, not the wrong letter', () {
    final first = start(Mode.findIt);
    final state = first.press(first.otherThanTarget()).state;

    expect(state.on(const Resumed()).played(), [FindLetter(state.findIt.target)]);
  });

  test('coming back to play mode stays silent, though repeat says the last letter', () {
    final state = startScreen.press('M').state;

    expectNoChange(state.on(const Resumed()), state);
    expect(state.on(const Repeat()).played(), [LetterName(letter('M'))]);
  });

  test('coming back to the start screen, a party or the play-again question stays silent', () {
    var party = start(Mode.findIt);
    for (var i = 0; i < starsPerParty; i++) {
      party = party.answer(party.findIt.target.char);
    }
    expect(party.phase, isA<Celebrating>());

    for (final state in [startScreen, party, askingToPlayAgain(Mode.findIt)]) {
      expectNoChange(state.on(const Resumed()), state);
    }
  });

  test('pictures starts with the picture and its word, and hides the letter', () {
    final t = startScreen.on(const ModeChosen(Mode.picture));
    final target = t.state.findIt.target;

    expect(t.state.pictured, target.word);
    expect(t.state.shown, isNull);
    expect(t.state.round.hint, isNull);
    expect(t.played(), [const ModeIntro(Mode.picture), AskWord(target.word)]);
  });

  test('pictures correct press reveals the letter next to its picture, then shows the next picture', () {
    final state = start(Mode.picture);
    final target = state.findIt.target;

    final t = state.press(target.char);

    expect(t.state.shown, target.grapheme);
    expect(t.state.pictured, target.word);
    expect(t.state.findIt.stars, 1);
    final next = t.state.findIt.target;
    expect(next, isNot(target));
    final played = t.played();
    expect(played.take(2), [IsFor(target.word), Tone.chime]);
    expect(played[2], isA<Praise>());
    expect(played.length, 3);
    expect(t.effects, contains(const React(Reaction.correct)));

    final settled = t.state.on(const Settled());
    expect(settled.played(), [AskWord(next.word)]);
    expect(settled.state.pictured, target.word);

    final prompted = settled.state.on(ClipStarted(AskWord(next.word))).state;
    expect(prompted.shown, isNull);
    expect(prompted.pictured, next.word);
  });

  test('pictures wrong press says the pressed letter, says try again, and asks about the same picture again', () {
    final state = start(Mode.picture);
    final target = state.findIt.target;
    final wrong = state.otherThanTarget();

    final t = state.press(wrong);

    expect(t.state.shown, letter(wrong).grapheme);
    expect(t.state.pictured, target.word);
    expectWrongPressPlays(t, wrong);
    expect(t.effects, contains(const React(Reaction.wrong)));

    final settled = t.state.on(const Settled());
    expect(settled.played(), [AskWord(target.word)]);

    final prompted = settled.state.on(ClipStarted(AskWord(target.word))).state;
    expect(prompted.shown, isNull);
    expect(prompted.pictured, target.word);
  });

  test('pictures steps up the hint on each miss and resets on the next word', () {
    var state = start(Mode.picture);
    final target = state.findIt.target;
    final wrong = state.otherThanTarget();
    state = state.answer(wrong);
    expect(state.round.hint, Hint(target, HintLevel.area));

    for (var i = 0; i < 2; i++) {
      state = state.answer(wrong);
    }
    expect(state.round.hint, Hint(target, HintLevel.letter));

    state = state.answer(target.char);
    expect(state.round.hint, isNull);
  });

  test('pictures never asks for the same word twice in a row', () {
    var state = start(Mode.picture);
    for (var i = 0; i < 200; i++) {
      final before = state.findIt.target;
      state = state.answer(before.char);
      if (state.phase is Celebrating) state = state.playAgain();
      expect(state.findIt.target, isNot(before));
    }
  });

  test('pictures fifth correct press celebrates with the word, then asks a new word', () {
    var state = start(Mode.picture);
    for (var i = 0; i < 4; i++) {
      state = state.answer(state.findIt.target.char);
    }
    final last = state.findIt.target;

    final party = state.press(last.char);

    expect(party.state.phase, isA<Celebrating>());
    expect(party.effects, contains(const Celebrate()));
    final played = party.played();
    expect(played[2], isA<Party>(), reason: '$played');
    expect(played, [IsFor(last.word), Tone.fanfare, played[2]]);
    expect(party.state.pictured, last.word);

    final after = party.state.on(const CelebrationFinished()).state.on(const PlayAgain());

    expect(after.state.round.mode, Mode.picture);
    expect(after.state.findIt.stars, 0);
    expect(after.state.findIt.target, isNot(last));
    expect(after.played().skip(1), [AskWord(after.state.findIt.target.word)]);
  });

  test('find it shows no picture', () {
    final state = start(Mode.findIt);

    expect(state.pictured, isNull);
    expect(state.press(state.findIt.target.char).state.pictured, isNull);
  });

  test('pressing the found letter again earns one star and counts no miss', () {
    final state = start(Mode.findIt);
    final target = state.findIt.target;
    final found = state.press(target.char).state;

    final t = found.press(target.char);

    expect(t.state.findIt.stars, 1);
    expect(t.state.findIt.misses, 0);
    expect(t.state.shown, target.grapheme);
    expect(t.effects, [const Settle()]);
  });

  test('every answer that does not start a party starts the quiet wait', () {
    final findIt = start(Mode.findIt);
    final abc = start(Mode.abcOrder);
    final answers = [
      findIt.press(findIt.findIt.target.char),
      findIt.press(findIt.otherThanTarget()),
      abc.press('A'),
      abc.press('M'),
    ];

    for (final t in answers) {
      expect(t.state.phase, isA<Settling>());
      expect(t.effects, contains(const Settle()), reason: '${t.effects}');
    }
  });

  test('mashing keys after a wrong press counts one miss and says nothing', () {
    final state = start(Mode.findIt);
    final target = state.findIt.target;
    final wrong = state.otherThanTarget();
    var mashed = state.press(wrong).state;

    final mash = [wrong, 'Q', wrong].where((it) => it != target.char);
    for (final c in mash) {
      final t = mashed.press(c);
      expect(t.played(), isEmpty);
      mashed = t.state;
    }

    expect(mashed.findIt.misses, 1);
    expect(mashed.findIt.stars, 0);
    expect(mashed.findIt.target, target);
    expect(mashed.shown, letter(wrong).grapheme);
    final prompt = mashed.on(const Settled()).played();
    expect(prompt.last, FindLetter(target));
    // Three keys or more after the answer are guessing, and a calm line comes first.
    if (mash.length > guessPresses) expect(prompt.first, isA<Calm>());
  });

  test('abc order A pressed twice counts no miss on B', () {
    final t = start(Mode.abcOrder).press('A').state.press('A');

    expect(t.state.abc.next, letter('B'));
    expect(t.state.abc.misses, 0);
    expect(t.played(), isEmpty);

    final next = t.state.on(const Settled()).state.answer('B');

    expect(next.abc.next, letter('C'));
    expect(next.abc.misses, 0);
  });

  test('the target pressed during the wait after a miss counts as found', () {
    final state = start(Mode.findIt);
    final target = state.findIt.target;
    final missed = state.press(state.otherThanTarget()).state;

    final t = missed.press(target.char);

    expect(t.state.findIt.stars, 1);
    expect(t.effects, contains(const React(Reaction.correct)));
  });

  test('abc order typed quickly counts every letter in order', () {
    var state = start(Mode.abcOrder);
    for (final c in ['A', 'B', 'C']) {
      state = state.press(c).state;
    }

    expect(state.abc.next, letter('D'));
    expect(state.abc.misses, 0);
  });

  test('a new find it target pressed during the wait does not count before its prompt', () {
    final state = start(Mode.findIt);
    final found = state.press(state.findIt.target.char).state;
    final next = found.findIt.target;

    final t = found.press(next.char);

    expect(t.state.findIt.stars, 1);
    expect(t.effects, [const Settle()]);
  });

  test('after the quiet wait the next press counts again', () {
    final first = start(Mode.findIt);
    final state = first.answer(first.findIt.target.char);

    final t = state.press(state.otherThanTarget());

    expect(t.state.findIt.misses, 1);
    expect(t.effects, contains(const React(Reaction.wrong)));
  });

  test('space, enter or coming back during the quiet wait says the prompt now and ends the wait', () {
    final state = start(Mode.findIt);
    final found = state.press(state.findIt.target.char).state;
    final next = found.findIt.target;

    for (final event in [const Repeat(), const Resumed()]) {
      final t = found.on(event);

      expect(t.state.phase, isA<Playing>());
      expect(t.played(), [FindLetter(next)]);
      expectNoChange(t.state.on(const Settled()), t.state);
    }
  });

  test('a late quiet wait end outside the wait does nothing', () {
    var celebrating = start(Mode.findIt);
    for (var i = 0; i < starsPerParty; i++) {
      celebrating = celebrating.answer(celebrating.findIt.target.char);
    }

    for (final state in [startScreen, start(Mode.findIt), celebrating, askingToPlayAgain(Mode.findIt)]) {
      expectNoChange(state.on(const Settled()), state);
    }
  });

  test('explore never waits between presses', () {
    final t = start(Mode.explore).press('K').state.press('K');

    expect(t.state.phase, isA<Playing>());
    expect(t.played(), [LetterName(letter('K'))]);
  });

  test('the answer that starts a party does not wait', () {
    var state = start(Mode.findIt);
    for (var i = 0; i < starsPerParty - 1; i++) {
      state = state.answer(state.findIt.target.char);
    }

    final party = state.press(state.findIt.target.char);

    expect(party.state.phase, isA<Celebrating>());
    expect(party.effects, isNot(contains(const Settle())));
  });

  test("a wait with no press glows the target's area, then its key, silently, in every mode with a prompt", () {
    for (final mode in [Mode.findIt, Mode.picture, Mode.abcOrder]) {
      final state = start(mode);
      final target = state.sought;

      final once = state.on(const Idle());
      final twice = once.state.on(const Idle());

      expect(once.state.round.hint, Hint(target, HintLevel.area), reason: '$mode');
      expect(twice.state.round.hint, Hint(target, HintLevel.key), reason: '$mode');
      expect([...once.played(), ...twice.played()], isEmpty, reason: '$mode');
      expect(twice.state.phase, isA<Playing>(), reason: '$mode');
    }
  });

  test('waiting alone never shows the letter, but a miss after it does', () {
    final waited = start(Mode.findIt).on(const Idle()).state.on(const Idle()).state;

    final t = waited.on(const Idle());
    expectNoChange(t, waited);

    final missed = waited.answer(waited.otherThanTarget());
    expect(missed.round.hint, Hint(waited.findIt.target, HintLevel.letter));
  });

  test('a miss after a wait steps the hint up from where the wait left it', () {
    final waited = start(Mode.findIt).on(const Idle()).state;

    final missed = waited.answer(waited.otherThanTarget());

    expect(missed.round.hint?.level, HintLevel.key);
  });

  test('a hint from waiting resets on the next target', () {
    final findIt = start(Mode.findIt).on(const Idle()).state;
    final abc = start(Mode.abcOrder).on(const Idle()).state;

    expect(findIt.answer(findIt.findIt.target.char).round.hint, isNull);
    expect(abc.answer('A').round.hint, isNull);
  });

  test('every prompt the child must answer starts the wait for a press', () {
    final findIt = start(Mode.findIt);
    final prompts = [
      startScreen.on(const ModeChosen(Mode.findIt)),
      startScreen.on(const ModeChosen(Mode.picture)),
      startScreen.on(const ModeChosen(Mode.abcOrder)),
      findIt.on(const Repeat()),
      findIt.on(const Resumed()),
      findIt.press(findIt.findIt.target.char).state.on(const Settled()),
      findIt.press(findIt.otherThanTarget()).state.on(const Repeat()),
      askingToPlayAgain(Mode.findIt).on(const PlayAgain()),
      findIt.on(const Idle()),
    ];

    for (final t in prompts) {
      expect(t.effects, contains(const WatchIdle()), reason: '${t.effects}');
    }
  });

  test('play has no prompt, so it never waits for a press', () {
    final t = startScreen.on(const ModeChosen(Mode.explore));

    expect(t.effects, isNot(contains(const WatchIdle())));
    expect(t.state.press('K').effects, isNot(contains(const WatchIdle())));
  });

  test('a wait with no press does nothing outside a waiting prompt', () {
    var celebrating = start(Mode.findIt);
    for (var i = 0; i < starsPerParty; i++) {
      celebrating = celebrating.answer(celebrating.findIt.target.char);
    }
    final findIt = start(Mode.findIt);
    final states = [
      startScreen,
      start(Mode.explore).press('K').state,
      findIt.press(findIt.otherThanTarget()).state,
      findIt.press(findIt.findIt.target.char).state,
      celebrating,
      askingToPlayAgain(Mode.findIt),
    ];

    for (final state in states) {
      expectNoChange(state.on(const Idle()), state);
    }
  });

  test('the party and the play-again question show no hint, even after misses', () {
    var state = start(Mode.findIt);
    for (var i = 0; i < starsPerParty - 1; i++) {
      state = state.answer(state.findIt.target.char);
    }
    for (var i = 0; i < 2; i++) {
      state = state.answer(state.otherThanTarget());
    }

    final party = state.press(state.findIt.target.char).state;

    expect(party.phase, isA<Celebrating>());
    expect(party.round.hint, isNull);
    expect(party.on(const CelebrationFinished()).state.round.hint, isNull);
  });
}
