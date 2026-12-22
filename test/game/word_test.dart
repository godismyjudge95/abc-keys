import 'dart:io';

import 'package:abc_keys/game/families.dart';
import 'package:abc_keys/game/letter.dart';
import 'package:abc_keys/game/phonics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every letter has a word that starts with it', () {
    final wrong = Letter.values.where((it) => it.word.text[0] != it.lower).toList();
    expect(wrong, isEmpty);
  });

  test('every word has a different picture file', () {
    final pictures = Letter.values.map((it) => it.word.picture).toList();
    expect(pictures.toSet().length, pictures.length);
    final missing = pictures.where((it) => !File('assets/pictures/$it.png').existsSync()).toList();
    expect(missing, isEmpty);
  });

  test('the picture manifest lists exactly the word pictures', () {
    final manifest = File('tools/pictures.tsv')
        .readAsLinesSync()
        .where((it) => it.trim().isNotEmpty && !it.startsWith('#'))
        .map((it) => it.split('\t').first)
        .where((it) => it.startsWith('picture_'))
        .toList();
    final words = {
      for (final letter in Letter.values) ...[letter.word, letter.keyWord],
      for (final it in spellWords) it.word,
      for (final family in families) ...family.words,
    };
    expect(manifest..sort(), words.map((it) => it.picture).toList()..sort());
    final missing = manifest.where((it) => !File('assets/pictures/$it.png').existsSync()).toList();
    expect(missing, isEmpty);
  });
}
