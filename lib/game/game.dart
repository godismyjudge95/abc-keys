import 'dart:math';

import 'clip.dart';
import 'families.dart';
import 'letter.dart';
import 'mode.dart';
import 'phonics.dart';
import 'progress.dart';
import 'shuffle_bag.dart';
import 'words.dart';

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

/// Owlivia says a sound and the child types the spelling that makes it: one letter, or two keys in order for "sh".
/// [queue] is the lesson; a missed spelling comes back later in it. [isNew] marks a spelling the child has never met:
/// the card shows it, and it does not count as first try. [ask] is the question for the current spelling. [typed]
/// counts the right keys of it typed so far. [misses] and [waits] count on the current spelling only.
final class SoundsRound extends Round {
  const SoundsRound(
    this.queue, {
    this.index = 0,
    this.typed = 0,
    this.misses = 0,
    this.waits = 0,
    this.isNew = false,
    this.ask = AskSound.which,
  });

  final List<Grapheme> queue;
  final int index;
  final int typed;
  final int misses;
  final int waits;
  final bool isNew;
  final AskSound ask;

  /// Null once every spelling is found, while the party plays.
  Grapheme? get target => index < queue.length ? queue[index] : null;

  /// The key to press next, or null while the party plays.
  Letter? get next => target?.letters[typed];

  /// Whether [letter] is a right next key. A one-letter sound takes any letter that says it, so C and K both say /k/;
  /// a two-letter one takes only its own letters, in order.
  bool takes(Letter letter) => switch (target) {
    null => false,
    final target when target.letters.length == 1 => letter.phoneme == target.phoneme,
    _ => letter == next,
  };

  @override
  Mode get mode => Mode.sounds;

  @override
  Hint? get hint {
    final next = this.next;
    return next == null ? null : Hint.after(misses + waits, next);
  }

  SoundsRound copyWith({int? typed, int? misses, int? waits}) => SoundsRound(
    queue,
    index: index,
    typed: typed ?? this.typed,
    misses: misses ?? this.misses,
    waits: waits ?? this.waits,
    isNew: isNew,
    ask: ask,
  );

  @override
  bool operator ==(Object other) =>
      other is SoundsRound &&
      _sameList(other.queue, queue) &&
      other.index == index &&
      other.typed == typed &&
      other.misses == misses &&
      other.waits == waits &&
      other.isNew == isNew &&
      other.ask == ask;

  @override
  int get hashCode => Object.hash(Object.hashAll(queue), index, typed, misses, waits, isNew, ask);

  @override
  String toString() =>
      'SoundsRound(${queue.map((it) => it.text).join(' ')}, index: $index, typed: $typed, misses: $misses, '
      'waits: $waits, new: $isNew)';
}

/// The child types a whole word, one box per sound. [typed] counts the letters typed so far; once it reaches the end
/// the word is done, and it stays on screen until [Settled] moves on. [misses] and [waits] count on the current box.
/// [slipped] is set by any wrong key on the word, and [helped] by a right key typed while the keyboard hint showed.
final class SpellRound extends Round {
  const SpellRound(
    this.queue, {
    this.index = 0,
    this.typed = 0,
    this.misses = 0,
    this.waits = 0,
    this.slipped = false,
    this.helped = false,
  });

  final List<SpellWord> queue;
  final int index;
  final int typed;
  final int misses;
  final int waits;
  final bool slipped;
  final bool helped;

  SpellWord get word => queue[index];

  bool get done => typed == word.letters.length;

  /// The key to press next, or null when the word is done.
  Letter? get next => done ? null : word.letters[typed];

  /// The box the next key goes in, or null when the word is done.
  Grapheme? get box {
    var end = 0;
    for (final box in word.boxes) {
      end += box.text.length;
      if (typed < end) return box;
    }
    return null;
  }

  /// The words finished in this round, the current one included once it is done.
  int get finished => index + (done ? 1 : 0);

  @override
  Mode get mode => Mode.spell;

  @override
  Hint? get hint {
    final next = this.next;
    return next == null ? null : Hint.after(misses + waits, next);
  }

  @override
  Word? get picture => word.word;

  SpellRound copyWith({List<SpellWord>? queue, int? typed, int? misses, int? waits, bool? slipped, bool? helped}) =>
      SpellRound(
        queue ?? this.queue,
        index: index,
        typed: typed ?? this.typed,
        misses: misses ?? this.misses,
        waits: waits ?? this.waits,
        slipped: slipped ?? this.slipped,
        helped: helped ?? this.helped,
      );

  @override
  bool operator ==(Object other) =>
      other is SpellRound &&
      _sameList(other.queue, queue) &&
      other.index == index &&
      other.typed == typed &&
      other.misses == misses &&
      other.waits == waits &&
      other.slipped == slipped &&
      other.helped == helped;

  @override
  int get hashCode => Object.hash(Object.hashAll(queue), index, typed, misses, waits, slipped, helped);

  @override
  String toString() =>
      'SpellRound(${word.word.text}, index: $index, typed: $typed, misses: $misses, waits: $waits, '
      'slipped: $slipped, helped: $helped)';
}

/// How a Words question gives its word: said sound by sound, for a child who does not know all its sounds yet, or
/// written with no sound, for a child who does.
enum WordsForm {
  listen,
  read;

  /// Read when the child knows the sound of every spelling in [word].
  static WordsForm of(SpellWord word, Progress progress) =>
      word.boxes.every(progress.knowsSound) ? WordsForm.read : WordsForm.listen;
}

/// Owlivia gives a word, by ear or in writing, and the child picks its picture from [choices]. [picked] is the last
/// picture picked; once it is the word, the word is done and stays on screen until [Settled] moves on. [misses] counts
/// wrong picks on the current word.
final class WordsRound extends Round {
  const WordsRound(
    this.queue, {
    required this.choices,
    required this.form,
    this.index = 0,
    this.misses = 0,
    this.picked,
  });

  final List<SpellWord> queue;
  final List<SpellWord> choices;
  final WordsForm form;
  final int index;
  final int misses;
  final SpellWord? picked;

  SpellWord get word => queue[index];

  bool get done => picked == word;

  /// The words found in this round, the current one included once it is done.
  int get finished => index + (done ? 1 : 0);

  @override
  Mode get mode => Mode.words;

  /// The answer is a picture, not a key.
  @override
  Hint? get hint => null;

  WordsRound copyWith({List<SpellWord>? queue, int? misses, SpellWord? picked}) => WordsRound(
    queue ?? this.queue,
    choices: choices,
    form: form,
    index: index,
    misses: misses ?? this.misses,
    picked: picked ?? this.picked,
  );

  @override
  bool operator ==(Object other) =>
      other is WordsRound &&
      _sameList(other.queue, queue) &&
      _sameList(other.choices, choices) &&
      other.form == form &&
      other.index == index &&
      other.misses == misses &&
      other.picked == picked;

  @override
  int get hashCode => Object.hash(Object.hashAll(queue), Object.hashAll(choices), form, index, misses, picked);

  @override
  String toString() =>
      'WordsRound(${word.word.text}, ${form.name}, choices: ${choices.map((it) => it.word.text).join(' ')}, '
      'index: $index, misses: $misses, picked: ${picked?.word.text})';
}

/// The child types first letters in front of [family]'s ending to make its words. [found] are the words made so far, in
/// the order made. [typed] is the letter in the first box, from the last key until [Settled] clears it. [misses] and
/// [waits] count since the last word found.
final class FamiliesRound extends Round {
  const FamiliesRound(this.family, {this.found = const [], this.typed, this.misses = 0, this.waits = 0});

  final Family family;
  final List<Word> found;
  final Letter? typed;
  final int misses;
  final int waits;

  bool get complete => found.length == family.words.length;

  @override
  Mode get mode => Mode.families;

  /// After a wait or two misses, the key of a word not found yet.
  @override
  Hint? get hint {
    final next = family.words.where((it) => !found.contains(it)).firstOrNull;
    if (next == null || (waits == 0 && misses < 2)) return null;
    return Hint(family.onsetOf(next), HintLevel.key);
  }

  FamiliesRound copyWith({List<Word>? found, Object? typed = _keep, int? misses, int? waits}) => FamiliesRound(
    family,
    found: found ?? this.found,
    typed: identical(typed, _keep) ? this.typed : typed as Letter?,
    misses: misses ?? this.misses,
    waits: waits ?? this.waits,
  );

  @override
  bool operator ==(Object other) =>
      other is FamiliesRound &&
      other.family == family &&
      _sameList(other.found, found) &&
      other.typed == typed &&
      other.misses == misses &&
      other.waits == waits;

  @override
  int get hashCode => Object.hash(family, Object.hashAll(found), typed, misses, waits);

  @override
  String toString() =>
      'FamiliesRound($family, found: ${found.map((it) => it.text).join(' ')}, typed: ${typed?.char}, '
      'misses: $misses, waits: $waits)';
}

/// The child who plays the modes that follow a child, with their progress. [today] is the day the controller counts answers on.
final class Learner {
  const Learner(this.profileId, this.progress, this.today);

  final String profileId;
  final Progress progress;
  final Day today;

  Learner withProgress(Progress progress) => Learner(profileId, progress, today);

  @override
  bool operator ==(Object other) =>
      other is Learner && other.profileId == profileId && other.progress == progress && other.today == today;

  @override
  int get hashCode => Object.hash(profileId, progress, today);

  @override
  String toString() => 'Learner($profileId, unit ${progress.unit}, day $today)';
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
/// nothing until [Settled] goes back to [Playing] and says the next prompt. The one exception is the first press, when
/// it is the right answer to a question the child already heard: the next letter in A to Z, or the target, or its
/// first key, after a miss. [presses] counts the keys pressed meanwhile. [calm] is set once the child mashed the keys
/// or kept guessing; the next prompt then starts with a calm line.
final class Settling extends Phase {
  const Settling({this.presses = 0, this.calm = false});

  final int presses;
  final bool calm;

  @override
  bool operator ==(Object other) => other is Settling && other.presses == presses && other.calm == calm;

  @override
  int get hashCode => Object.hash(Settling, presses, calm);
}

/// The most keys pressed while an answer is said that are still not guessing.
const guessPresses = 2;

final class Celebrating extends Phase {
  const Celebrating();
}

final class AskingToPlayAgain extends Phase {
  const AskingToPlayAgain();
}

/// The children's animals show, and [mode] starts when one is picked.
final class ChoosingLearner extends Phase {
  const ChoosingLearner(this.mode);

  final Mode mode;

  @override
  bool operator ==(Object other) => other is ChoosingLearner && other.mode == mode;

  @override
  int get hashCode => Object.hash(ChoosingLearner, mode);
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

/// [shown] is the last answer the child typed, drawn big on the card until the next prompt starts: one letter, or a
/// two-letter spelling in Sounds.
/// [pictured] is the picture on the card. After a correct press in Pictures or A to Z it is the found letter's word,
/// though the round has already moved on, until the next prompt starts.
/// [phrases] is required, so no new state can forget which phrases were said.
/// [learner] is the child who plays the modes that follow a child. Once chosen, they stay for the session.
final class GameState {
  GameState(
    this.round,
    this.phrases, {
    this.shown,
    this.phase = const Playing(),
    Object? pictured = _keep,
    this.learner,
  }) : pictured = identical(pictured, _keep) ? round.picture : pictured as Word?;

  final Round round;
  final Phrases phrases;
  final Grapheme? shown;
  final Phase phase;
  final Word? pictured;
  final Learner? learner;

  GameState copyWith({
    Round? round,
    Phrases? phrases,
    Object? shown = _keep,
    Phase? phase,
    Object? pictured = _keep,
    Object? learner = _keep,
  }) => GameState(
    round ?? this.round,
    phrases ?? this.phrases,
    shown: identical(shown, _keep) ? this.shown : shown as Grapheme?,
    phase: phase ?? this.phase,
    pictured: identical(pictured, _keep) ? this.pictured : pictured,
    learner: identical(learner, _keep) ? this.learner : learner as Learner?,
  );

  @override
  bool operator ==(Object other) =>
      other is GameState &&
      other.round == round &&
      other.phrases == phrases &&
      other.shown == shown &&
      other.phase == phase &&
      other.pictured == pictured &&
      other.learner == learner;

  @override
  int get hashCode => Object.hash(round, phrases, shown, phase, pictured, learner);

  @override
  String toString() =>
      'GameState($round, shown: ${shown?.text}, phase: ${phase.runtimeType}, pictured: $pictured, learner: $learner)';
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

/// The child is mashing the keyboard: many keys at once or in a quick burst. None of them is an answer.
final class Mashing extends GameEvent {
  const Mashing();
}

/// A tap on a Words picture, or its number key: [index] counts from 0 in [WordsRound.choices]. While
/// [AskingToPlayAgain], a number key starts the new round, as a letter does.
final class ChoicePicked extends GameEvent {
  const ChoicePicked(this.index);

  final int index;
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

/// A child was picked, or the controller picked the only one. While [ChoosingLearner], their mode starts.
final class LearnerChosen extends GameEvent {
  const LearnerChosen(this.learner);

  final Learner learner;
}

/// The child's animal on the game screen: pick who plays again.
final class ChangeLearner extends GameEvent {
  const ChangeLearner();
}

/// The grown-up removed the child who was playing.
final class LearnerRemoved extends GameEvent {
  const LearnerRemoved();
}

/// The menu button on the game screen: back to the start screen, which is the menu, with a new greeting. The round
/// ends, and its waits come to nothing there. The child who plays stays. No key sends it.
final class BackToMenu extends GameEvent {
  const BackToMenu();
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

/// The child's progress changed and must be stored.
final class SaveProgress extends Effect {
  const SaveProgress(this.profileId, this.progress);

  final String profileId;
  final Progress progress;

  @override
  bool operator ==(Object other) => other is SaveProgress && other.profileId == profileId && other.progress == progress;

  @override
  int get hashCode => Object.hash(profileId, progress);

  @override
  String toString() => 'SaveProgress($profileId)';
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
  ModeChosen(:final mode) => _begin(state, mode, random),
  LearnerChosen(:final learner) => switch (state.phase) {
    ChoosingLearner(:final mode) => _begin(state.copyWith(learner: learner), mode, random),
    _ => Transition(state.copyWith(learner: learner)),
  },
  ChangeLearner() => _chooseLearner(state, state.round.mode),
  LearnerRemoved() => Transition(state.copyWith(learner: null)),
  BackToMenu() => _menu(state, random),
  CelebrationFinished() => switch (state) {
    GameState(phase: Phase phase) when phase is! Celebrating => Transition(state),
    GameState(round: ExploreRound()) => Transition(state.copyWith(phase: const Playing())),
    _ => Transition(state.copyWith(phase: const AskingToPlayAgain()), [
      _play([_pick(Again.values, random)]),
    ]),
  },
  ChoicePicked(:final index) => switch ((state.phase, state.round)) {
    (Playing(), final WordsRound round) => _choose(state, round, index, random),
    (Settling(), final WordsRound round) =>
      round.misses > 0 && !round.done && round.choices.elementAtOrNull(index) == round.word
          ? _choose(state.copyWith(phase: const Playing()), round, index, random)
          : Transition(state, const [Settle()]),
    (AskingToPlayAgain(), _) => _playAgain(state, random),
    _ => Transition(state),
  },
  Repeat() => switch (state.phase) {
    Welcome(:final hello) => Transition(state, [
      _play([hello]),
    ]),
    Playing() => Transition(
      _teaching(state),
      _orElse(_ask(state.round), [
        if (state.shown case final shown?) _play([for (final letter in shown.letters) LetterName(letter)]),
      ]),
    ),
    Settling() => _prompted(state, random),
    Celebrating() => Transition(state),
    AskingToPlayAgain() => _playAgain(state, random),
    ChoosingLearner() => Transition(state, [
      _play([Line.whoIsPlaying]),
    ]),
  },
  Resumed() => switch (state.phase) {
    Playing() || Settling() => _prompted(state, random),
    Welcome() || Celebrating() || AskingToPlayAgain() || ChoosingLearner() => Transition(state),
  },
  LetterPressed(:final letter) => switch (state.phase) {
    Welcome() => _press(state.copyWith(phase: const Playing()), letter, random),
    Playing() => _press(state, letter, random),
    // Words takes pictures, not letters.
    Settling() when state.round is WordsRound => Transition(state),
    Settling(:final presses, :final calm) =>
      presses == 0 && _takesWhileSettling(state.round, letter)
          ? _press(state.copyWith(phase: const Playing()), letter, random)
          : Transition(
              state.copyWith(
                phase: Settling(presses: presses + 1, calm: calm || presses + 1 > guessPresses),
              ),
              const [Settle()],
            ),
    Celebrating() || ChoosingLearner() => Transition(state),
    AskingToPlayAgain() => _playAgain(state, random),
  },
  Settled() => state.phase is Settling ? _prompted(state, random) : Transition(state),
  // Mashing does not cut off what is said. Once the keys stop, a calm line comes before the prompt.
  Mashing() => switch (state.phase) {
    Playing() => Transition(state.copyWith(phase: const Settling(calm: true)), const [Settle()]),
    Settling(:final presses) => Transition(state.copyWith(phase: Settling(presses: presses, calm: true)), const [
      Settle(),
    ]),
    _ => Transition(state),
  },
  Idle() => switch (_waited(state.round)) {
    final waited? when state.phase is Playing => Transition(state.copyWith(round: waited), const [WatchIdle()]),
    _ => Transition(state),
  },
  PlayAgain() => state.phase is AskingToPlayAgain ? _playAgain(state, random) : Transition(state),
  // The question's first clip starts it, so the last answer, or what was taught, leaves the card.
  ClipStarted(:final clip) => Transition(
    _questionStart(state.round) == clip ? state.copyWith(shown: null, pictured: state.round.picture) : state,
  ),
};

/// The start screen with a new greeting, keeping the child and the phrases said.
Transition _menu(GameState state, Random random) {
  final hello = nextHello(null, random);
  return Transition(welcome(hello).copyWith(phrases: state.phrases, learner: state.learner), [
    _play([hello]),
  ]);
}

/// Starts [mode], or first asks who plays when the mode needs a child and none is chosen.
Transition _begin(GameState state, Mode mode, Random random) {
  final learner = state.learner;
  if (mode.needsLearner && learner == null) return _chooseLearner(state, mode);
  final round = _start(mode, learner, random);
  return Transition(
    _teaching(GameState(round, state.phrases, learner: learner)),
    _ask(round, before: [ModeIntro(mode)]),
  );
}

Transition _chooseLearner(GameState state, Mode mode) =>
    Transition(state.copyWith(phase: ChoosingLearner(mode), shown: null), [
      _play([Line.whoIsPlaying]),
    ]);

/// [learner] is set for the modes that need one.
Round _start(Mode mode, Learner? learner, Random random) => switch (mode) {
  Mode.explore => const ExploreRound(),
  Mode.findIt => FindItRound(Cue.name, _pickTarget(null, random)),
  Mode.picture => FindItRound(Cue.picture, _pickTarget(null, random)),
  Mode.abcOrder => const AbcOrderRound(),
  Mode.sounds => _soundsAt(
    [for (final item in learner!.progress.lesson(ItemKind.sound, learner.today, random)) (item as SoundItem).grapheme],
    0,
    learner.progress,
    random,
  ),
  Mode.spell => SpellRound([
    for (final item in learner!.progress.lesson(ItemKind.word, learner.today, random)) (item as WordItem).word,
  ]),
  Mode.words => _wordsAt(
    [for (final item in learner!.progress.lesson(ItemKind.read, learner.today, random)) (item as ReadItem).word],
    0,
    learner.progress,
    random,
  ),
  Mode.families => FamiliesRound(_pickFamily(null, learner!.progress, random)),
};

/// The Words round at [index] of [queue], with its form and pictures decided now, from what the child knows now.
WordsRound _wordsAt(List<SpellWord> queue, int index, Progress progress, Random random) {
  final word = queue[index];
  final open = [for (final item in progress.open(ItemKind.read)) (item as ReadItem).word];
  return WordsRound(
    queue,
    index: index,
    form: WordsForm.of(word, progress),
    choices: [word, ...distractors(word, open, random)]..shuffle(random),
  );
}

/// A family the child's level opens, other than [last] when there is another.
Family _pickFamily(Family? last, Progress progress, Random random) {
  final open = familiesFor(progress.unit);
  final others = open.where((it) => it != last).toList();
  return _pick(others.isEmpty ? open : others, random);
}

/// The Sounds round at [index] of [queue], with a new question for that letter.
SoundsRound _soundsAt(List<Grapheme> queue, int index, Progress progress, Random random) => SoundsRound(
  queue,
  index: index,
  isNew: index < queue.length && progress.records[SoundItem(queue[index])] == null,
  ask: _pick(AskSound.values, random),
);

/// The key or tap that starts the new round is not an answer.
Transition _playAgain(GameState state, Random random) {
  final round = _afterParty(state.round, state.learner, random);
  return Transition(_teaching(GameState(round, state.phrases, learner: state.learner)), [
    ..._ask(round, before: [_pick(Start.values, random)]),
    const React(Reaction.start),
  ]);
}

Round _afterParty(Round round, Learner? learner, Random random) => switch (round) {
  ExploreRound() => round,
  FindItRound(:final cue, :final target) => FindItRound(cue, _pickTarget(target, random)),
  AbcOrderRound() => const AbcOrderRound(),
  SoundsRound() || SpellRound() || WordsRound() => _start(round.mode, learner, random),
  FamiliesRound(:final family) => FamiliesRound(_pickFamily(family, learner!.progress, random)),
};

List<Clip> _prompt(Round round) => switch (round) {
  ExploreRound() => const [],
  FindItRound(:final cue, :final target) => [cue.prompt(target)],
  AbcOrderRound(:final next) => [if (next != null) FindLetter(next)],
  SoundsRound(:final target?, :final isNew, :final misses, :final ask) => [
    if (isNew && misses == 0) ...[Line.newLetter, ..._says(target), SayWord(target.keyWord)],
    _asking(target, ask),
    target.phoneme,
  ],
  SoundsRound() => const [],
  // Spell walks the child through the word: it is sounded out, then each sound is asked for. After a miss the word is
  // sounded out again; after two, Owlivia says which letters make the sound, and the key glows.
  SpellRound(:final word, :final box?, :final typed, :final misses) => [
    if (typed == 0 && misses == 0) ...[
      AskSpell(word.word),
      for (final box in word.boxes) box.phoneme,
      SayWord(word.word),
    ] else if (misses > 0) ...[
      SayWord(word.word),
      for (final box in word.boxes) box.phoneme,
    ],
    if (misses >= 2) ..._says(box) else ...[_asking(box, AskSound.which), box.phoneme],
  ],
  SpellRound() => const [],
  WordsRound(:final done) when done => const [],
  WordsRound(:final word, form: WordsForm.listen) => [WordsAsk.listen, ..._soundsOf(word.boxes)],
  WordsRound(form: WordsForm.read) => [WordsAsk.read],
  FamiliesRound(:final family) => [Line.familiesAsk, ..._soundsOf(family.rime)],
};

/// The question for [sound]: [ask] for one letter, "Which letters say" for two.
Clip _asking(Grapheme sound, AskSound ask) => sound.letters.length > 1 ? Line.whichLettersSay : ask;

/// The clip that starts the question itself. A new sound is taught first, so its question starts at [SoundsRound.ask].
Clip? _questionStart(Round round) => switch (round) {
  SoundsRound(:final target?, :final ask) => _asking(target, ask),
  _ => _prompt(round).firstOrNull,
};

/// A new sound is taught before it is asked: the card shows it with its picture until the question starts. The
/// question then shows only "?", because the letter and its picture would give the answer away.
GameState _teaching(GameState state) => switch (state.round) {
  SoundsRound(:final target?, isNew: true, misses: 0) => state.copyWith(shown: target, pictured: target.keyWord),
  _ => state,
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
    SoundsRound() => round.copyWith(waits: round.waits + 1),
    SpellRound() => round.copyWith(waits: round.waits + 1),
    WordsRound() => null,
    FamiliesRound() => round.copyWith(waits: round.waits + 1),
  };
}

/// Says the answer and waits for the child to stop pressing before the next prompt.
Transition _answered(GameState state, List<Clip> answer, Reaction reaction) =>
    Transition(state.copyWith(phase: const Settling()), [Play(answer), React(reaction), const Settle()]);

/// Whether [letter] answers a question the child already heard, so it counts before the next prompt plays: the target
/// after a miss, the next letter in A to Z, the next key of a word being spelled, or a new family word after a miss.
bool _takesWhileSettling(Round round, Letter letter) => switch (round) {
  ExploreRound() => false,
  FindItRound(:final target, :final misses) => misses > 0 && letter == target,
  AbcOrderRound(:final next) => letter == next,
  SoundsRound(:final misses) => misses > 0 && round.takes(letter),
  SpellRound(:final next, :final typed, :final misses) => (typed > 0 || misses > 0) && letter == next,
  WordsRound() => false,
  FamiliesRound(:final family, :final found, :final misses) =>
    misses > 0 &&
        switch (family.wordFor(letter)) {
          null => false,
          final word => !found.contains(word),
        },
};

/// A spelled or picked word stays on screen until the quiet after it; then the next word comes. A family's first box
/// empties for the next word.
Round _settled(Round round, Learner? learner, Random random) => switch (round) {
  SpellRound(:final done, :final queue, :final index) when done => SpellRound(queue, index: index + 1),
  WordsRound(:final done, :final queue, :final index) when done => _wordsAt(
    queue,
    index + 1,
    learner!.progress,
    random,
  ),
  FamiliesRound(:final typed) when typed != null => round.copyWith(typed: null),
  _ => round,
};

Transition _prompted(GameState state, Random random) {
  final round = _settled(state.round, state.learner, random);
  final calm = [if (state.phase case Settling(calm: true)) _pick(Calm.values, random)];
  return Transition(_teaching(state.copyWith(round: round, phase: const Playing())), _ask(round, before: calm));
}

Transition _press(GameState state, Letter letter, Random random) {
  switch (state.round) {
    case ExploreRound(:final presses):
      final count = presses + 1;
      final next = state.copyWith(round: ExploreRound(count), shown: letter.grapheme, pictured: null);
      if (count % explorePressesPerParty == 0) return _party(next, [LetterName(letter)], Reaction.pressed, random);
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
        return _party(
          state.copyWith(round: found, shown: letter.grapheme, pictured: found.picture),
          [answer],
          Reaction.correct,
          random,
        );
      }
      final next = FindItRound(round.cue, _pickTarget(letter, random), stars: stars);
      return _praised(state.copyWith(round: next, shown: letter.grapheme, pictured: round.picture), [answer], random);

    case final AbcOrderRound round:
      final expected = round.next;
      if (expected == null) throw StateError('a finished A to Z round only exists after its party starts');
      if (letter != expected) return _miss(state, round.copyWith(misses: round.misses + 1), letter, random);
      final advanced = AbcOrderRound(done: round.done + 1);
      final next = state.copyWith(round: advanced, shown: letter.grapheme, pictured: letter.word);
      final answer = IsFor(letter.word);
      if (advanced.next == null) return _party(next, [answer], Reaction.correct, random);
      return _answered(next, [answer, Tone.chime], Reaction.correct);

    case final SoundsRound round:
      final target = round.target;
      if (target == null) throw StateError('a finished Sounds round only exists after its party starts');
      // A wrong key, first or second, starts the spelling again.
      if (!round.takes(letter)) {
        return _answered(
          state.copyWith(
            round: round.copyWith(typed: 0, misses: round.misses + 1),
            shown: letter.grapheme,
          ),
          [..._says(letter.grapheme), Tone.boop, _pick(Retry.values, random)],
          Reaction.wrong,
        );
      }
      // The first key of two shows on the card and waits for the second, as in a two-letter Spell box.
      if (round.typed + 1 < target.letters.length) {
        return Transition(state.copyWith(round: round.copyWith(typed: round.typed + 1), shown: null), const [
          React(Reaction.pressed),
          WatchIdle(),
        ]);
      }
      // What the child typed: C answers /k/ as C, and "sh" as "sh".
      final answer = target.letters.length == 1 ? letter.grapheme : target;
      final learner = state.learner!;
      final progress = learner.progress.answered(
        SoundItem(target),
        learner.today,
        firstTry: round.misses == 0 && round.waits == 0 && !round.isNew,
        missed: round.misses > 0,
      );
      final queue = round.misses > 0 ? requeue(round.queue, round.index) : round.queue;
      final next = _soundsAt(queue, round.index + 1, progress, random);
      final answered = state.copyWith(
        round: next,
        learner: learner.withProgress(progress),
        shown: answer,
        pictured: answer.keyWord,
      );
      final clips = [..._says(answer), SayWord(answer.keyWord)];
      final save = SaveProgress(learner.profileId, progress);
      if (next.target == null) return _party(answered, clips, Reaction.correct, random).and(save);
      return _praised(answered, clips, random).and(save);

    case final SpellRound round:
      final (next, box) = (round.next, round.box);
      if (next == null || box == null) throw StateError('a spelled word waits in Settling or a party');
      if (letter != next) {
        return _answered(state.copyWith(round: round.copyWith(misses: round.misses + 1, slipped: true)), [
          ..._says(letter.grapheme),
          Tone.boop,
          _pick(Retry.values, random),
        ], Reaction.wrong);
      }
      final typed = round.copyWith(typed: round.typed + 1, helped: round.helped || round.hint != null);
      if (typed.box != box) return _spelled(state, typed.copyWith(misses: 0, waits: 0), box, random);
      return Transition(state.copyWith(round: typed), const [React(Reaction.pressed), WatchIdle()]);

    case WordsRound():
      return Transition(state);

    case final FamiliesRound round:
      final word = round.family.wordFor(letter);
      if (word == null) {
        return _answered(
          state.copyWith(
            round: round.copyWith(typed: letter, misses: round.misses + 1),
          ),
          [letter.phoneme, Tone.boop, _pick(Retry.values, random)],
          Reaction.wrong,
        );
      }
      if (round.found.contains(word)) {
        return _answered(state.copyWith(round: round.copyWith(typed: letter)), [SayWord(word)], Reaction.pressed);
      }
      final made = state.copyWith(
        round: round.copyWith(found: [...round.found, word], typed: letter, misses: 0, waits: 0),
      );
      final clips = [letter.phoneme, ..._soundsOf(round.family.rime), SayWord(word)];
      if ((made.round as FamiliesRound).complete) return _party(made, clips, Reaction.correct, random);
      return _answered(made, [...clips, Tone.chime], Reaction.correct);
  }
}

/// The child picked the picture at [index] in [round]. The right one says the word sound by sound and whole, and stores
/// the answer; a wrong one says what it is, and from the second miss sounds the word out again as help.
Transition _choose(GameState state, WordsRound round, int index, Random random) {
  final picked = round.choices.elementAtOrNull(index);
  if (picked == null) return Transition(state);
  final word = round.word;
  if (picked != word) {
    final missed = round.copyWith(misses: round.misses + 1, picked: picked);
    return _answered(state.copyWith(round: missed), [
      SayWord(picked.word),
      Tone.boop,
      _pick(Retry.values, random),
      if (missed.misses >= 2) ..._soundsOf(word.boxes),
    ], Reaction.wrong);
  }
  final learner = state.learner!;
  final progress = learner.progress.answered(
    ReadItem(word),
    learner.today,
    firstTry: round.misses == 0,
    missed: round.misses > 0,
  );
  final queue = round.misses > 0 ? requeue(round.queue, round.index) : round.queue;
  final answered = state.copyWith(
    round: round.copyWith(queue: queue, picked: word),
    learner: learner.withProgress(progress),
  );
  final clips = [..._soundsOf(word.boxes), SayWord(word.word)];
  final save = SaveProgress(learner.profileId, progress);
  if (round.index == queue.length - 1) return _party(answered, clips, Reaction.correct, random).and(save);
  return _praised(answered, clips, random).and(save);
}

/// [round] has just filled [box]. When the word is done, says every sound and the word, and stores the answer.
Transition _spelled(GameState state, SpellRound round, Grapheme box, Random random) {
  if (!round.done) {
    return Transition(state.copyWith(round: round), [
      _play([box.phoneme, ..._prompt(round)]),
      const React(Reaction.pressed),
      const WatchIdle(),
    ]);
  }
  final learner = state.learner!;
  final word = round.word;
  final progress = learner.progress.answered(
    WordItem(word),
    learner.today,
    firstTry: !round.slipped && !round.helped,
    missed: round.slipped,
  );
  final queue = round.slipped ? requeue(round.queue, round.index) : round.queue;
  final answered = state.copyWith(
    round: round.copyWith(queue: queue),
    learner: learner.withProgress(progress),
  );
  final answer = [..._soundsOf(word.boxes), SayWord(word.word)];
  final save = SaveProgress(learner.profileId, progress);
  if (round.index == queue.length - 1) return _party(answered, answer, Reaction.correct, random).and(save);
  return _praised(answered, answer, random).and(save);
}

/// Says [answer], a chime and the next praise, then settles.
Transition _praised(GameState state, List<Clip> answer, Random random) {
  final (praise, bag) = state.phrases.praise.draw(random);
  return _answered(
    state.copyWith(
      phrases: Phrases(praise: bag, party: state.phrases.party),
    ),
    [...answer, Tone.chime, praise],
    Reaction.correct,
  );
}

extension on Transition {
  Transition and(Effect effect) => Transition(state, [...effects, effect]);
}

Transition _party(GameState state, List<Clip> answer, Reaction reaction, Random random) {
  final (line, bag) = state.phrases.party.draw(random);
  return Transition(
    state.copyWith(
      phase: const Celebrating(),
      phrases: Phrases(praise: state.phrases.praise, party: bag),
    ),
    [
      _play([...answer, Tone.fanfare, line]),
      React(reaction),
      const Celebrate(),
    ],
  );
}

Transition _miss(GameState state, Round round, Letter pressed, Random random) => _answered(
  state.copyWith(round: round, shown: pressed.grapheme, pictured: round.picture),
  [LetterName(pressed), Tone.boop, _pick(Retry.values, random)],
  Reaction.wrong,
);

/// Each spelling's sound, in order: "c… a… t".
List<Clip> _soundsOf(List<Grapheme> spellings) => [for (final it in spellings) it.phoneme];

/// "S says sss", or "S, H says shh" for a two-letter spelling.
List<Clip> _says(Grapheme grapheme) => [
  for (final letter in grapheme.letters.sublist(0, grapheme.letters.length - 1)) LetterName(letter),
  LetterSays(grapheme.letters.last),
  grapheme.phoneme,
];

Play _play(List<Clip> clips) => Play(clips);

List<Effect> _orElse(List<Effect> effects, List<Effect> fallback) => effects.isEmpty ? fallback : effects;

Letter _pickTarget(Letter? except, Random random) => _pick(Letter.values.where((it) => it != except).toList(), random);

T _pick<T>(List<T> items, Random random) => items[random.nextInt(items.length)];

bool _sameList<T>(List<T> a, List<T> b) =>
    a.length == b.length && Iterable.generate(a.length).every((i) => a[i] == b[i]);
