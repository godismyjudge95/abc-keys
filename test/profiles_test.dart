import 'dart:io';

import 'package:abc_keys/profiles/profiles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a profile survives JSON, and an unknown animal is dropped', () {
    const profile = Profile('fox-1', Avatar.fox);
    expect(Profile.fromJson(profile.toJson()), profile);
    expect(Profile.fromJson({'id': 'x', 'avatar': 'dragon'}), isNull);
  });

  test('every animal has a picture, and the manifest lists exactly the animals', () {
    final manifest = File('tools/pictures.tsv')
        .readAsLinesSync()
        .where((it) => it.trim().isNotEmpty && !it.startsWith('#'))
        .map((it) => it.split('\t').first)
        .where((it) => it.startsWith('avatar_'))
        .toList();
    expect(manifest..sort(), Avatar.values.map((it) => it.picture).toList()..sort());
    for (final avatar in Avatar.values) {
      expect(File('assets/pictures/${avatar.picture}.png').existsSync(), isTrue, reason: avatar.name);
    }
  });
}
