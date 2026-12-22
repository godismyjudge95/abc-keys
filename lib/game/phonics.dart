import 'clip.dart';
import 'letter.dart';

/// One speech sound, said short and with no added "uh". Its clip is the sound alone.
enum Phoneme implements Clip {
  s,
  a,
  t,
  p,
  i,
  n,
  m,
  d,
  g,
  o,
  k,
  e,
  u,
  r,
  h,
  b,
  f,
  l,
  j,
  v,
  w,
  ks,
  y,
  z,
  kw,
  sh,
  ch,
  th,
  ng;

  @override
  String get rawName => 'sound_$name';
}

/// A spelling of one sound: one letter, or two ("ck", "sh"). [letters] are the keys to type, in order.
final class Grapheme {
  const Grapheme(this.text, this.phoneme);

  /// One letter, or a two-letter spelling that a unit teaches.
  factory Grapheme.of(String text) => text.length == 1 ? Letter.of(text).grapheme : Grapheme(text, _digraphs[text]!);

  final String text;
  final Phoneme phoneme;

  List<Letter> get letters => [for (final char in text.split('')) Letter.of(char)];

  /// The unit that teaches this spelling.
  int get unit => text.length == 1 ? Letter.of(text).unit : _digraphUnits[text]!;

  /// A word that has this sound, said after a Sounds answer. "bath" and "ring" have it at the end, as "fox" has X's.
  /// A two-letter spelling of a sound that one letter also spells, such as ck, has none.
  Word get keyWord => text.length == 1 ? Letter.of(text).keyWord : Word(_digraphKeyWords[text]!);

  @override
  bool operator ==(Object other) => other is Grapheme && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => 'Grapheme($text)';
}

const _digraphs = {
  'ck': Phoneme.k,
  'll': Phoneme.l,
  'gg': Phoneme.g,
  'sh': Phoneme.sh,
  'ch': Phoneme.ch,
  'th': Phoneme.th,
  'ng': Phoneme.ng,
};

const _digraphUnits = {'ck': 4, 'll': 5, 'gg': 5, 'sh': 7, 'ch': 7, 'th': 7, 'ng': 7};

const _digraphKeyWords = {'sh': 'ship', 'ch': 'chick', 'th': 'bath', 'ng': 'ring'};

/// The first unit and the last. A child's level is a unit number.
const firstUnit = 1;
const lastUnit = 8;

/// The units in teaching order (Letters and Sounds). Unit 8 has no new spellings: it opens the blend words.
const unitSpellings = [
  ['s', 'a', 't', 'p'],
  ['i', 'n', 'm', 'd'],
  ['g', 'o', 'c', 'k'],
  ['e', 'u', 'r', 'ck'],
  ['h', 'b', 'f', 'l', 'll', 'gg'],
  ['j', 'v', 'w', 'x', 'y', 'z', 'q'],
  ['sh', 'ch', 'th', 'ng'],
  <String>[],
];

/// The single letters, in teaching order.
final List<Letter> lettersInOrder = [
  for (final unit in unitSpellings)
    for (final text in unit)
      if (text.length == 1) Letter.of(text),
];

/// The spellings Sounds mode asks for, in teaching order: every single letter, and each two-letter spelling whose sound
/// no single letter makes. ck, ll and gg are left out: "which letters say /k/" would have three right answers.
final List<Grapheme> soundGraphemes = [
  for (final unit in unitSpellings)
    for (final text in unit)
      if (text.length == 1 || !Letter.values.any((it) => it.phoneme == _digraphs[text])) Grapheme.of(text),
];

extension LetterSound on Letter {
  /// C and K both say /k/; X says /ks/ and Q says /kw/.
  Phoneme get phoneme => switch (this) {
    Letter.c => Phoneme.k,
    Letter.x => Phoneme.ks,
    Letter.q => Phoneme.kw,
    _ => Phoneme.values.byName(lower),
  };

  Grapheme get grapheme => Grapheme(lower, phoneme);

  /// A word that has the letter's sound, said after a Sounds answer. Only X has it at the end: "X says ks, like fox".
  Word get keyWord => Word(_keyWords[this]!);

  int get unit => _units[this]!;
}

final Map<Letter, int> _units = {
  for (final (i, unit) in unitSpellings.indexed)
    for (final text in unit)
      if (text.length == 1) Letter.of(text): i + 1,
};

const _keyWords = {
  Letter.s: 'sun',
  Letter.a: 'ant',
  Letter.t: 'turtle',
  Letter.p: 'pig',
  Letter.i: 'igloo',
  Letter.n: 'nose',
  Letter.m: 'map',
  Letter.d: 'dog',
  Letter.g: 'goat',
  Letter.o: 'octopus',
  Letter.c: 'cat',
  Letter.k: 'kite',
  Letter.e: 'egg',
  Letter.u: 'umbrella',
  Letter.r: 'rat',
  Letter.h: 'hat',
  Letter.b: 'bus',
  Letter.f: 'fish',
  Letter.l: 'lion',
  Letter.j: 'jellyfish',
  Letter.v: 'violin',
  Letter.w: 'web',
  Letter.x: 'fox',
  Letter.y: 'yo-yo',
  Letter.z: 'zebra',
  Letter.q: 'queen',
};

/// A word to spell in Spell mode: a picture, and one box per sound.
final class SpellWord {
  /// [spelling] is the word with each two-letter box in brackets: "du[ck]". A [blend] word has two consonant sounds
  /// side by side that the child says as one chunk, such as "fr" in frog.
  SpellWord(String spelling, {this.blend = false})
    : boxes = graphemesOf(spelling),
      word = Word(spelling.replaceAll(RegExp(r'[\[\]]'), ''));

  final Word word;
  final List<Grapheme> boxes;
  final bool blend;

  /// The keys to type, in order.
  List<Letter> get letters => [for (final box in boxes) ...box.letters];

  /// The unit of its newest spelling. Blend words wait for unit 8.
  int get unit => blend ? lastUnit : boxes.map((it) => it.unit).reduce((a, b) => a > b ? a : b);

  @override
  bool operator ==(Object other) => other is SpellWord && other.word == word;

  @override
  int get hashCode => word.hashCode;

  @override
  String toString() => 'SpellWord(${word.text})';
}

/// The spellings of [spelling], where each two-letter spelling is in brackets: "du[ck]" is d, u, ck.
List<Grapheme> graphemesOf(String spelling) => [
  for (final match in RegExp(r'\[(\w\w)\]|\w').allMatches(spelling)) Grapheme.of(match[1] ?? match[0]!),
];

/// The Spell words in teaching order.
final List<SpellWord> spellWords = [
  for (final spelling in [
    'map', 'man', 'ant', //
    'cat', 'dog', 'pig', 'cap', 'can',
    'sun', 'cup', 'rat', 'pen', 'ten', 'du[ck]', 'ro[ck]', 'so[ck]',
    'bed', 'bus', 'bat', 'hat', 'hut', 'leg', 'bug', 'be[ll]', 'e[gg]',
    'fox', 'ox', 'web',
    '[sh]ip', 'fi[sh]', '[sh]e[ll]', '[ch]i[ck]', 'ba[th]', 'ri[ng]',
  ])
    SpellWord(spelling),
  for (final spelling in ['milk', 'tent', 'nest', 'frog', 'crab', 'drum']) SpellWord(spelling, blend: true),
];
