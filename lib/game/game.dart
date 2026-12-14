import 'dart:math';

import 'clip.dart';
import 'letter.dart';
import 'mode.dart';
import 'shuffle_bag.dart';

/// How a [FindItRound] asks for its hidden letter, and how it names the letter once the child finds it.
enum Cue {
  name(Mode.findIt),
  picture(Mode.picture);

  const Cue(this.mode);

  final Mode mode;

  Clip prompt(Letter target) => switch (this) {
    Cue.name => FindLetter(target),
    Cue.picture => AskWord(target.word),
  };

  Clip answer(Letter letter) => switch (this) {
    Cue.name => LetterName(letter),
    Cue.picture => IsFor(letter.word),
  };
}

/// Each level shows more than the one before it and keeps what that one showed.
enum HintLevel { area, key, letter }

/// Help to find [letter] on the keyboard.
final class Hint {
  const Hint(this.letter, this.level);

  final Letter letter;
  final HintLevel level;

  /// The letter itself, once the hint shows it.
  Letter? get revealed => level == HintLevel.letter ? letter : null;

  /// One level more for each miss or wait on [letter].
  static Hint? after(int steps, Letter letter) =>
      steps <= 0 ? null : Hint(letter, HintLevel.values[min(steps, HintLevel.values.length) - 1]);

  @override
  bool operator ==(Object other) => other is Hint && other.letter == letter && other.level == level;

  @override
  int get hashCode => Object.hash(letter, level);
}

/// The letter the child must press is heard, never seen. Each miss or long wait makes [hint] show more of where it is.
sealed class Round {
  const Round();

  Mode get mode;

  Hint? get hint;

  Word? get picture => null;
}

final class ExploreRound extends Round {
  const ExploreRound([this.presses = 0]);

  final int presses;

  @override
  Mode get mode => Mode.explore;

  @override
  Hint? get hint => null;

  @override
  bool operator ==(Object other) => other is ExploreRound && other.presses == presses;

  @override
  int get hashCode => Object.hash(ExploreRound, presses);

  @override
  String toString() => 'ExploreRound($presses)';
}

/// [misses] counts wrong presses and [waits] counts waits with no press, on the current [target] only.
final class FindItRound extends Round {
  const FindItRound(this.cue, this.target, {this.stars = 0, this.misses = 0, this.waits = 0});

  final Cue cue;
  final Letter target;
  final int stars;
  final int misses;
  final int waits;

  @override
  Mode get mode => cue.mode;

  @override
  Hint? get hint => Hint.after(misses + waits, target);

  @override
  Word? get picture => cue == Cue.picture ? target.word : null;

  FindItRound copyWith({int? misses, int? waits}) =>
      FindItRound(cue, target, stars: stars, misses: misses ?? this.misses, waits: waits ?? this.waits);

  @override
  bool operator ==(Object other) =>
      other is FindItRound &&
      other.cue == cue &&
      other.target == target &&
      other.stars == stars &&
      other.misses == misses &&
      other.waits == waits;

  @override
  int get hashCode => Object.hash(cue, target, stars, misses, waits);

  @override
  String toString() => 'FindItRound(${cue.name}, ${target.char}, stars: $stars, misses: $misses, waits: $waits)';
}

/// [done] counts letters already pressed in order; 26 only while celebrating. [misses] and [waits] count on [next].
final class AbcOrderRound extends Round {
  const AbcOrderRound({this.done = 0, this.misses = 0, this.waits = 0});

  final int done;
  final int misses;
  final int waits;

  @override
  Mode get mode => Mode.abcOrder;

  Letter? get next => done < Letter.values.length ? Letter.values[done] : null;

  @override
  Hint? get hint {
    final next = this.next;
    return next == null ? null : Hint.after(misses + waits, next);
  }

  AbcOrderRound copyWith({int? misses, int? waits}) =>
      AbcOrderRound(done: done, misses: misses ?? this.misses, waits: waits ?? this.waits);

  @override
  bool operator ==(Object other) =>
      other is AbcOrderRound && other.done == done && other.misses == misses && other.waits == waits;

  @override
  int get hashCode => Object.hash(AbcOrderRound, done, misses, waits);

  @override
  String toString() => 'AbcOrderRound(done: $done, misses: $misses, waits: $waits)';
}

/// [Welcome] is the start screen. A party ends in [AskingToPlayAgain], except in Explore, which has no round to win and
/// goes back to [Playing].
sealed class Phase {
  const Phase();
}

final class Welcome extends Phase {
  const Welcome(this.hello);

  final Hello hello;

  @override
  bool operator ==(Object other) => other is Welcome && other.hello == hello;

  @override
  int get hashCode => Object.hash(Welcome, hello);
}

final class Playing extends Phase {
  const Playing();
}

/// After an answer that does not start a party. Young children often press the same key again, so a press counts for
/// nothing until [Settled] goes back to [Playing] and says the next prompt. The one exception is the right answer to a
/// question the child already heard: the next letter in A to Z, or the target after a miss.
final class Settling extends Phase {
  const Settling();
}

final class Celebrating extends Phase {
  const Celebrating();
}

final class AskingToPlayAgain extends Phase {
  const AskingToPlayAgain();
}

/// Phrase groups that should not repeat soon. They outlive rounds and modes.
final class Phrases {
  const Phrases({this.praise = const ShuffleBag(Praise.values), this.party = const ShuffleBag(Party.values)});

  final ShuffleBag<Praise> praise;
  final ShuffleBag<Party> party;

  @override
  bool operator ==(Object other) => other is Phrases && other.praise == praise && other.party == party;

  @override
  int get hashCode => Object.hash(praise, party);
}

const _keep = Object();

/// [shown] is the last letter the child pressed, drawn big on the card until the next prompt starts.
/// [pictured] is the picture on the card. After a correct press in Pictures or A to Z it is the found letter's word,
/// though the round has already moved on, until the next prompt starts.
/// [phrases] is required, so no new state can forget which phrases were said.
final class GameState {
  GameState(this.round, this.phrases, {this.shown, this.phase = const Playing(), Object? pictured = _keep})
    : pictured = identical(pictured, _keep) ? round.picture : pictured as Word?;

  final Round round;
  final Phrases phrases;
  final Letter? shown;
  final Phase phase;
  final Word? pictured;

  GameState copyWith({Round? round, Phrases? phrases, Object? shown = _keep, Phase? phase, Object? pictured = _keep}) =>
      GameState(
        round ?? this.round,
        phrases ?? this.phrases,
        shown: identical(shown, _keep) ? this.shown : shown as Letter?,
        phase: phase ?? this.phase,
        pictured: identical(pictured, _keep) ? this.pictured : pictured,
      );

  @override
  bool operator ==(Object other) =>
      other is GameState &&
      other.round == round &&
      other.phrases == phrases &&
      other.shown == shown &&
      other.phase == phase &&
      other.pictured == pictured;

  @override
  int get hashCode => Object.hash(round, phrases, shown, phase, pictured);

  @override
  String toString() => 'GameState($round, shown: ${shown?.char}, phase: ${phase.runtimeType}, pictured: $pictured)';
}

sealed class GameEvent {
  const GameEvent();
}

final class LetterPressed extends GameEvent {
  const LetterPressed(this.letter);

  final Letter letter;
}

final class ModeChosen extends GameEvent {
  const ModeChosen(this.mode);

  final Mode mode;
}

final class Repeat extends GameEvent {
  const Repeat();
}

/// The app is back on screen after it was hidden, which cut off every clip. Only a round's prompt is said again.
/// The start screen, a party, the play-again question and Play, which has no prompt, stay silent.
final class Resumed extends GameEvent {
  const Resumed();
}

final class CelebrationFinished extends GameEvent {
  const CelebrationFinished();
}

/// The child stopped pressing for a moment and the answer is said.
final class Settled extends GameEvent {
  const Settled();
}

/// The child pressed nothing for a while after a prompt.
final class Idle extends GameEvent {
  const Idle();
}

/// The play-again button. While [AskingToPlayAgain], a letter, Space or Enter does the same.
final class PlayAgain extends GameEvent {
  const PlayAgain();
}

final class ClipStarted extends GameEvent {
  const ClipStarted(this.clip);

  final Clip clip;
}

/// [start] greets a new round after play again.
enum Reaction { pressed, correct, wrong, start }

sealed class Effect {
  const Effect();
}

/// Plays clips one after another on the app's only sound channel, cutting off whatever was playing.
final class Play extends Effect {
  const Play(this.clips);

  final List<Clip> clips;

  @override
  bool operator ==(Object other) =>
      other is Play &&
      other.clips.length == clips.length &&
      Iterable.generate(clips.length).every((i) => other.clips[i] == clips[i]);

  @override
  int get hashCode => Object.hashAll(clips);

  @override
  String toString() => 'Play($clips)';
}

final class React extends Effect {
  const React(this.reaction);

  final Reaction reaction;

  @override
  bool operator ==(Object other) => other is React && other.reaction == reaction;

  @override
  int get hashCode => Object.hash(React, reaction);

  @override
  String toString() => 'React(${reaction.name})';
}

/// Starts a big celebration that must end with [CelebrationFinished].
final class Celebrate extends Effect {
  const Celebrate();
}

/// Starts the quiet wait again from now. It must end with [Settled].
final class Settle extends Effect {
  const Settle();
}

/// Starts the wait for a press again from the end of the current clips. With no press it ends with [Idle].
final class WatchIdle extends Effect {
  const WatchIdle();
}

final class Transition {
  const Transition(this.state, [this.effects = const []]);

  final GameState state;
  final List<Effect> effects;
}

const explorePressesPerParty = 15;
const starsPerParty = 5;

/// The start screen. Its round is the Play round that a letter press continues.
GameState welcome(Hello hello) => GameState(const ExploreRound(), const Phrases(), phase: Welcome(hello));

/// Any greeting but [last], so the app never greets the same way twice in a row, even across launches.
Hello nextHello(Hello? last, Random random) => _pick(Hello.values.where((it) => it != last).toList(), random);

Transition reduce(GameState state, GameEvent event, Random random) => switch (event) {
  ModeChosen(:final mode) => () {
    final round = _start(mode, random);
    return Transition(GameState(round, state.phrases), _ask(round, before: [ModeIntro(mode)]));
  }(),
  CelebrationFinished() => switch (state) {
    GameState(phase: Phase phase) when phase is! Celebrating => Transition(state),
    GameState(round: ExploreRound()) => Transition(state.copyWith(phase: const Playing())),
    _ => Transition(state.copyWith(phase: const AskingToPlayAgain()), [
      _play([_pick(Again.values, random)]),
    ]),
  },
  Repeat() => switch (state.phase) {
    Welcome(:final hello) => Transition(state, [
      _play([hello]),
    ]),
    Playing() => Transition(
      state,
      _orElse(_ask(state.round), [
        if (state.shown case final shown?) _play([LetterName(shown)]),
      ]),
    ),
    Settling() => _prompted(state),
    Celebrating() => Transition(state),
    AskingToPlayAgain() => _playAgain(state, random),
  },
  Resumed() => switch (state.phase) {
    Playing() || Settling() => _prompted(state),
    Welcome() || Celebrating() || AskingToPlayAgain() => Transition(state),
  },
  LetterPressed(:final letter) => switch (state.phase) {
    Welcome() => _press(state.copyWith(phase: const Playing()), letter, random),
    Playing() => _press(state, letter, random),
    Settling() =>
      letter == _heardAnswer(state.round)
          ? _press(state.copyWith(phase: const Playing()), letter, random)
          : Transition(state, const [Settle()]),
    Celebrating() => Transition(state),
    AskingToPlayAgain() => _playAgain(state, random),
  },
  Settled() => state.phase is Settling ? _prompted(state) : Transition(state),
  Idle() => switch (_waited(state.round)) {
    final waited? when state.phase is Playing => Transition(state.copyWith(round: waited), const [WatchIdle()]),
    _ => Transition(state),
  },
  PlayAgain() => state.phase is AskingToPlayAgain ? _playAgain(state, random) : Transition(state),
  ClipStarted(:final clip) => Transition(
    _prompt(state.round).contains(clip) ? state.copyWith(shown: null, pictured: state.round.picture) : state,
  ),
};

Round _start(Mode mode, Random random) => switch (mode) {
  Mode.explore => const ExploreRound(),
  Mode.findIt => FindItRound(Cue.name, _pickTarget(null, random)),
  Mode.picture => FindItRound(Cue.picture, _pickTarget(null, random)),
  Mode.abcOrder => const AbcOrderRound(),
};

/// The key or tap that starts the new round is not an answer.
Transition _playAgain(GameState state, Random random) {
  final round = _afterParty(state.round, random);
  return Transition(GameState(round, state.phrases), [
    ..._ask(round, before: [_pick(Start.values, random)]),
    const React(Reaction.start),
  ]);
}

Round _afterParty(Round round, Random random) => switch (round) {
  ExploreRound() => round,
  FindItRound(:final cue, :final target) => FindItRound(cue, _pickTarget(target, random)),
  AbcOrderRound() => const AbcOrderRound(),
};

List<Clip> _prompt(Round round) => switch (round) {
  ExploreRound() => const [],
  FindItRound(:final cue, :final target) => [cue.prompt(target)],
  AbcOrderRound(:final next) => [if (next != null) FindLetter(next)],
};

/// Plays [before], then the round's prompt, and waits for the child to answer it. Play has no prompt to wait on.
List<Effect> _ask(Round round, {List<Clip> before = const []}) {
  final prompt = _prompt(round);
  final clips = [...before, ...prompt];
  return [if (clips.isNotEmpty) Play(clips), if (prompt.isNotEmpty) const WatchIdle()];
}

/// The round after a wait with no press, or null when the wait adds no help: in Play, or once the key glows.
Round? _waited(Round round) {
  final level = round.hint?.level;
  if (level != null && level.index >= HintLevel.key.index) return null;
  return switch (round) {
    ExploreRound() => null,
    FindItRound() => round.copyWith(waits: round.waits + 1),
    AbcOrderRound() => round.copyWith(waits: round.waits + 1),
  };
}

/// Says the answer and waits for the child to stop pressing before the next prompt.
Transition _answered(GameState state, List<Clip> answer, Reaction reaction) =>
    Transition(state.copyWith(phase: const Settling()), [Play(answer), React(reaction), const Settle()]);

/// The answer the child can know before the next prompt plays, or null when only the prompt can tell it.
Letter? _heardAnswer(Round round) => switch (round) {
  ExploreRound() => null,
  FindItRound(:final target, :final misses) => misses > 0 ? target : null,
  AbcOrderRound(:final next) => next,
};

Transition _prompted(GameState state) => Transition(state.copyWith(phase: const Playing()), _ask(state.round));

Transition _press(GameState state, Letter letter, Random random) {
  switch (state.round) {
    case ExploreRound(:final presses):
      final count = presses + 1;
      final next = GameState(ExploreRound(count), state.phrases, shown: letter);
      if (count % explorePressesPerParty == 0) return _party(next, LetterName(letter), Reaction.pressed, random);
      return Transition(next, [
        _play([LetterName(letter)]),
        const React(Reaction.pressed),
      ]);

    case final FindItRound round:
      if (letter != round.target) return _miss(state, round.copyWith(misses: round.misses + 1), letter, random);
      final stars = round.stars + 1;
      final answer = round.cue.answer(letter);
      if (stars == starsPerParty) {
        final found = FindItRound(round.cue, round.target, stars: stars);
        return _party(GameState(found, state.phrases, shown: letter), answer, Reaction.correct, random);
      }
      final next = FindItRound(round.cue, _pickTarget(letter, random), stars: stars);
      final (praise, bag) = state.phrases.praise.draw(random);
      return _answered(
        GameState(
          next,
          Phrases(praise: bag, party: state.phrases.party),
          shown: letter,
          pictured: round.picture,
        ),
        [answer, Tone.chime, praise],
        Reaction.correct,
      );

    case final AbcOrderRound round:
      final expected = round.next;
      if (expected == null) throw StateError('a finished A to Z round only exists after its party starts');
      if (letter != expected) return _miss(state, round.copyWith(misses: round.misses + 1), letter, random);
      final advanced = AbcOrderRound(done: round.done + 1);
      final next = GameState(advanced, state.phrases, shown: letter, pictured: letter.word);
      final answer = IsFor(letter.word);
      if (advanced.next == null) return _party(next, answer, Reaction.correct, random);
      return _answered(next, [answer, Tone.chime], Reaction.correct);
  }
}

Transition _party(GameState state, Clip answer, Reaction reaction, Random random) {
  final (line, bag) = state.phrases.party.draw(random);
  return Transition(
    state.copyWith(
      phase: const Celebrating(),
      phrases: Phrases(praise: state.phrases.praise, party: bag),
    ),
    [
      _play([answer, Tone.fanfare, line]),
      React(reaction),
      const Celebrate(),
    ],
  );
}

Transition _miss(GameState state, Round round, Letter pressed, Random random) => _answered(
  GameState(round, state.phrases, shown: pressed),
  [LetterName(pressed), Tone.boop, _pick(Retry.values, random)],
  Reaction.wrong,
);

Play _play(List<Clip> clips) => Play(clips);

List<Effect> _orElse(List<Effect> effects, List<Effect> fallback) => effects.isEmpty ? fallback : effects;

Letter _pickTarget(Letter? except, Random random) => _pick(Letter.values.where((it) => it != except).toList(), random);

T _pick<T>(List<T> items, Random random) => items[random.nextInt(items.length)];
