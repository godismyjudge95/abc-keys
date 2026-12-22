import 'dart:convert';

import 'package:abc_keys/update/release.dart';
import 'package:flutter_test/flutter_test.dart';

const _apkUrl = 'https://github.com/godismyjudge95/abc-keys/releases/download/v2.3.0/abc-keys.apk';

String _release({
  Object? tag = 'v2.3.0',
  Object? draft = false,
  Object? prerelease = false,
  List<Object?> assets = const [
    {'name': 'notes.txt', 'browser_download_url': 'https://example.com/notes.txt'},
    {'name': 'abc-keys.apk', 'browser_download_url': _apkUrl, 'size': 61234567},
  ],
}) =>
    jsonEncode({'tag_name': tag, 'name': 'ABC Keys 2.3.0', 'draft': draft, 'prerelease': prerelease, 'assets': assets});

void main() {
  test('the latest release gives its version and APK', () {
    expect(parseLatestRelease(_release()), (version: '2.3.0', apk: Uri.parse(_apkUrl)));
  });

  test('a tag without a v keeps its version', () {
    expect(parseLatestRelease(_release(tag: '2.3.0'))?.version, '2.3.0');
  });

  test('a draft or a prerelease is no release', () {
    expect(parseLatestRelease(_release(draft: true)), isNull);
    expect(parseLatestRelease(_release(prerelease: true)), isNull);
  });

  test('a release without the APK is no release', () {
    expect(parseLatestRelease(_release(assets: [])), isNull);
    expect(
      parseLatestRelease(
        _release(
          assets: [
            {'name': 'abc-keys-2.3.0.apk', 'browser_download_url': _apkUrl},
          ],
        ),
      ),
      isNull,
    );
  });

  test('anything else is no release', () {
    for (final garbage in [
      '',
      'not json',
      '<html>rate limited</html>',
      'null',
      '[]',
      '{"message": "Not Found", "documentation_url": "https://docs.github.com"}',
      _release(tag: 230),
      _release(draft: 'false'),
      _release(assets: ['abc-keys.apk']),
    ]) {
      expect(parseLatestRelease(garbage), isNull, reason: garbage);
    }
  });
}
