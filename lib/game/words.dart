import 'dart:math';

import 'phonics.dart';

const _vowels = {Phoneme.a, Phoneme.e, Phoneme.i, Phoneme.o, Phoneme.u};

/// Two other words to show beside [target] in Words mode, chosen from [open]. A child who looks only at the first letter
/// must not find the answer by it, so the best are words with the same vowel and the same last sound (cat: hat, rat);
/// then words with the same first sound (cat: cap, can); then any open word. Ties break at random. Never the target,
/// and never two words with the same picture.
List<SpellWord> distractors(SpellWord target, List<SpellWord> open, Random random) {
  int rank(SpellWord word) {
    if (_vowel(word) == _vowel(target) && word.boxes.last.phoneme == target.boxes.last.phoneme) return 0;
    if (word.boxes.first.phoneme == target.boxes.first.phoneme) return 1;
    return 2;
  }

  final others = open.where((it) => it != target).toList()..shuffle(random);
  final ranked = [for (var r = 0; r <= 2; r++) ...others.where((it) => rank(it) == r)];
  final pictures = {target.word.picture};
  return [
    for (final word in ranked)
      if (pictures.add(word.word.picture)) word,
  ].take(2).toList();
}

Phoneme? _vowel(SpellWord word) => word.boxes.map((it) => it.phoneme).where(_vowels.contains).firstOrNull;
