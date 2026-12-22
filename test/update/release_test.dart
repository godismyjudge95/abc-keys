import 'package:abc_keys/update/release.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a tag URL gives its version and APK', () {
    expect(releaseFromLocation('https://github.com/godismyjudge95/abc-keys/releases/tag/v2.2.0'), (
      version: '2.2.0',
      apk: Uri.parse('https://github.com/godismyjudge95/abc-keys/releases/download/v2.2.0/abc-keys.apk'),
    ));
  });

  test('a tag without a v keeps its version', () {
    expect(releaseFromLocation('https://github.com/godismyjudge95/abc-keys/releases/tag/2.3.0')?.version, '2.3.0');
  });

  test('no Location is no release', () {
    expect(releaseFromLocation(null), isNull);
    expect(releaseFromLocation(''), isNull);
  });

  test('a URL that is not a release tag is no release', () {
    for (final url in [
      // Where releases/latest goes while there is no release.
      'https://github.com/godismyjudge95/abc-keys/releases',
      'https://github.com/login?return_to=%2Fgodismyjudge95%2Fabc-keys',
      'https://github.com/someone-else/abc-keys/releases/tag/v2.2.0',
      'http://github.com/godismyjudge95/abc-keys/releases/tag/v2.2.0',
      'https://github.com/godismyjudge95/abc-keys/releases/tag/v2.3.0-beta',
      'https://github.com/godismyjudge95/abc-keys/releases/tag/v2.2.0/../../evil',
      '/godismyjudge95/abc-keys/releases/tag/v2.2.0',
    ]) {
      expect(releaseFromLocation(url), isNull, reason: url);
    }
  });

  test('garbage is no release', () {
    for (final garbage in ['not a url', '{"tag_name": "v2.2.0"}', 'v2.2.0', ' \n ']) {
      expect(releaseFromLocation(garbage), isNull, reason: garbage);
    }
  });
}
