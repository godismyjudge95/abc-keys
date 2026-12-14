import 'dart:io';

import 'package:abc_keys/game/clip.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every clip has a generated sound file', () {
    final missing = Clip.all.map((it) => it.rawName).where((it) => !File('assets/audio/$it.wav').existsSync()).toList();
    expect(missing, isEmpty);
  });

  test('the clip manifest lists exactly the spoken clips', () {
    final manifest = File('tools/clips.tsv')
        .readAsLinesSync()
        .where((it) => it.trim().isNotEmpty && !it.startsWith('#'))
        .map((it) => it.split('\t').first)
        .toList();
    final spoken = Clip.all.where((it) => it is! Tone).map((it) => it.rawName).toList();
    expect(manifest..sort(), spoken..sort());
  });
}
