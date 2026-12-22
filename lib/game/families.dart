import 'dart:math';

import 'letter.dart';
import 'phonics.dart';

/// Words that end the same way, such as cat, hat and bat. The child types a first letter in front of the [rime] to make
/// one. Every word has a picture and a "say" clip.
final class Family {
  /// [rime] is written as a Spell word is, with each two-letter spelling in brackets: "o[ck]".
  Family(String rime, List<String> words) : rime = graphemesOf(rime), words = [for (final text in words) Word(text)];

  final List<Grapheme> rime;
  final List<Word> words;

  String get ending => rime.map((it) => it.text).join();

  /// The word that [letter] makes in front of the rime, or null when it makes none of this family's words.
  Word? wordFor(Letter letter) => words.where((it) => it.text == '${letter.lower}$ending').firstOrNull;

  /// The letter that makes [word].
  Letter onsetOf(Word word) => Letter.of(word.text[0]);

  /// The unit of its newest letter or spelling.
  int get unit => [for (final it in rime) it.unit, for (final word in words) onsetOf(word).unit].reduce(max);

  @override
  String toString() => 'Family(_$ending)';
}

/// The Families mode word families.
final List<Family> families = [
  Family('at', ['cat', 'hat', 'bat', 'rat']),
  Family('an', ['man', 'can', 'fan', 'pan']),
  Family('en', ['pen', 'ten', 'hen']),
  Family('o[ck]', ['sock', 'rock', 'lock']),
  Family('i[ng]', ['ring', 'wing', 'king']),
];

/// The families a child at [unit] plays: those whose letters the unit covers. Below the first family's unit, that
/// family's unit still opens, with the keyboard hint to help, as Spell starts with its first words.
List<Family> familiesFor(int unit) {
  final reach = max(unit, families.map((it) => it.unit).reduce(min));
  return [
    for (final family in families)
      if (family.unit <= reach) family,
  ];
}
