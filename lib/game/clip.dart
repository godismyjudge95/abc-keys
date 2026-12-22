import 'families.dart';
import 'letter.dart';
import 'mode.dart';
import 'phonics.dart';

/// One recorded line. [rawName] names its file in assets/audio; tools/clips.tsv and tools/gen-audio.sh use the same names.
abstract class Clip {
  const Clip();

  String get rawName;

  static final List<Clip> all = [
    for (final letter in Letter.values) LetterName(letter),
    for (final letter in Letter.values) FindLetter(letter),
    for (final mode in Mode.values) ModeIntro(mode),
    for (final letter in Letter.values) AskWord(letter.word),
    for (final letter in Letter.values) IsFor(letter.word),
    ...Praise.values,
    ...Retry.values,
    ...Calm.values,
    ...Party.values,
    ...Again.values,
    ...Hello.values,
    ...Start.values,
    ...Tone.values,
    ...Phoneme.values,
    for (final letter in Letter.values) LetterSays(letter),
    ...AskSound.values,
    ...WordsAsk.values,
    ...Line.values,
    for (final word in {
      for (final letter in Letter.values) letter.keyWord,
      for (final it in spellWords) it.word,
      for (final family in families) ...family.words,
    })
      SayWord(word),
    for (final it in spellWords) AskSpell(it.word),
  ];
}

final class LetterName extends Clip {
  const LetterName(this.letter);

  final Letter letter;

  @override
  String get rawName => 'name_${letter.lower}';

  @override
  bool operator ==(Object other) => other is LetterName && other.letter == letter;

  @override
  int get hashCode => Object.hash(LetterName, letter);

  @override
  String toString() => 'LetterName(${letter.char})';
}

final class FindLetter extends Clip {
  const FindLetter(this.letter);

  final Letter letter;

  @override
  String get rawName => 'find_${letter.lower}';

  @override
  bool operator ==(Object other) => other is FindLetter && other.letter == letter;

  @override
  int get hashCode => Object.hash(FindLetter, letter);

  @override
  String toString() => 'FindLetter(${letter.char})';
}

final class ModeIntro extends Clip {
  const ModeIntro(this.mode);

  final Mode mode;

  @override
  String get rawName => 'intro_${_snake(mode.name)}';

  @override
  bool operator ==(Object other) => other is ModeIntro && other.mode == mode;

  @override
  int get hashCode => Object.hash(ModeIntro, mode);

  @override
  String toString() => 'ModeIntro(${mode.name})';
}

/// "Apple! What letter does apple start with?"
final class AskWord extends Clip {
  const AskWord(this.word);

  final Word word;

  @override
  String get rawName => 'word_${word.key}';

  @override
  bool operator ==(Object other) => other is AskWord && other.word == word;

  @override
  int get hashCode => Object.hash(AskWord, word);

  @override
  String toString() => 'AskWord(${word.text})';
}

/// "A is for apple!"
final class IsFor extends Clip {
  const IsFor(this.word);

  final Word word;

  @override
  String get rawName => 'is_for_${word.key}';

  @override
  bool operator ==(Object other) => other is IsFor && other.word == word;

  @override
  int get hashCode => Object.hash(IsFor, word);

  @override
  String toString() => 'IsFor(${word.text})';
}

/// "S says", before the letter's sound.
final class LetterSays extends Clip {
  const LetterSays(this.letter);

  final Letter letter;

  @override
  String get rawName => 'says_${letter.lower}';

  @override
  bool operator ==(Object other) => other is LetterSays && other.letter == letter;

  @override
  int get hashCode => Object.hash(LetterSays, letter);

  @override
  String toString() => 'LetterSays(${letter.char})';
}

/// "Map!": the word alone.
final class SayWord extends Clip {
  const SayWord(this.word);

  final Word word;

  @override
  String get rawName => 'say_${word.key}';

  @override
  bool operator ==(Object other) => other is SayWord && other.word == word;

  @override
  int get hashCode => Object.hash(SayWord, word);

  @override
  String toString() => 'SayWord(${word.text})';
}

/// "Map! Can you spell map?"
final class AskSpell extends Clip {
  const AskSpell(this.word);

  final Word word;

  @override
  String get rawName => 'spell_${word.key}';

  @override
  bool operator ==(Object other) => other is AskSpell && other.word == word;

  @override
  int get hashCode => Object.hash(AskSpell, word);

  @override
  String toString() => 'AskSpell(${word.text})';
}

/// The question before a sound in Sounds mode: "Which letter says" /s/?
enum AskSound implements Clip {
  which,
  find;

  @override
  String get rawName => 'ask_sound_$name';
}

/// The question before a word in Words mode: "Listen! Which picture is it?" before its sounds, or "Can you read this
/// word?" over the written word.
enum WordsAsk implements Clip {
  listen,
  read;

  @override
  String get rawName => 'words_$name';
}

/// Lines said in one place only.
enum Line implements Clip {
  /// Before a sound the child has not met.
  newLetter,

  /// Over the children's animals, before a mode that follows a child.
  whoIsPlaying,

  /// The question before a two-letter sound: "Which letters say" /sh/?
  whichLettersSay,

  /// "Make words that end with…", before a word family's ending, sound by sound.
  familiesAsk;

  @override
  String get rawName => this == whichLettersSay ? 'ask_sounds_which' : _snake(name);
}

/// After a correct press that does not end the round.
enum Praise implements Clip {
  greatJob,
  youFoundIt,
  awesome,
  hooray,
  wellDone,
  yay,
  youGotIt,
  superb,
  amazing,
  niceOne,
  thatsRight,
  goodThinking,
  highFive;

  /// `super` is a Dart keyword, so its value is [superb] and only its file keeps the spoken word.
  @override
  String get rawName => 'praise_${_snake(this == superb ? 'super' : name)}';
}

/// "Oops! Try again!" after a wrong press.
enum Retry implements Clip {
  oops,
  notQuite,
  uhOh,
  whoops;

  @override
  String get rawName => 'retry_${_snake(name)}';
}

/// Before the next prompt, after the child mashed the keys or kept guessing.
enum Calm implements Clip {
  oneKey,
  listenFirst,
  stopAndThink,
  noRush;

  @override
  String get rawName => 'calm_${_snake(name)}';
}

/// At the start of a party.
enum Party implements Clip {
  youDidIt,
  fiveStars,
  woohoo,
  wayToGo;

  @override
  String get rawName => 'party_${_snake(name)}';
}

/// "Do you want to play again?" after a party.
enum Again implements Clip {
  doYouWant,
  wantTo,
  shouldWe,
  readyForMore,
  letsPlay;

  @override
  String get rawName => 'again_${_snake(name)}';
}

/// "Hi! I'm Owlivia! Pick a game, or press a letter to start!" on the start screen.
enum Hello implements Clip {
  pickAGame,
  chooseAGame,
  getStarted;

  @override
  String get rawName => 'hello_${_snake(name)}';
}

/// "Here we go!" before the first prompt of a new round.
enum Start implements Clip {
  hereWeGo,
  letsGo;

  @override
  String get rawName => 'start_${_snake(name)}';
}

enum Tone implements Clip {
  chime,
  boop,
  fanfare;

  @override
  String get rawName => 'tone_${_snake(name)}';
}

String _snake(String camel) => camel
    .replaceAllMapped(RegExp('([a-z])([A-Z])'), (m) => '${m[1]}_${m[2]}')
    .replaceAllMapped(RegExp('([A-Z])([A-Z][a-z])'), (m) => '${m[1]}_${m[2]}')
    .toLowerCase();
