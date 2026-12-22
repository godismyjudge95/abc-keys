import 'package:abc_keys/update/version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a higher major, minor or patch is newer', () {
    expect(isNewer('3.0.0', than: '2.9.9'), isTrue);
    expect(isNewer('2.3.0', than: '2.2.9'), isTrue);
    expect(isNewer('2.2.1', than: '2.2.0'), isTrue);
  });

  test('parts compare as numbers, not text', () {
    expect(isNewer('2.10.0', than: '2.9.0'), isTrue);
    expect(isNewer('2.9.0', than: '2.10.0'), isFalse);
  });

  test('the same or an older version is not newer', () {
    expect(isNewer('2.2.0', than: '2.2.0'), isFalse);
    expect(isNewer('2.1.5', than: '2.2.0'), isFalse);
    expect(isNewer('1.9.9', than: '2.0.0'), isFalse);
  });

  test('a leading v and a build number are ignored', () {
    expect(isNewer('v2.3.0', than: '2.2.0'), isTrue);
    expect(isNewer('v2.2.0', than: '2.2.0+7'), isFalse);
    expect(isNewer('2.2.1', than: 'v2.2.0+7'), isTrue);
  });

  test('anything that is not x.y.z is never newer', () {
    for (final odd in ['', 'latest', '2.3', '2.3.0-beta', '2.3.0.1', 'vv2.3.0', '2.x.0']) {
      expect(isNewer(odd, than: '2.2.0'), isFalse, reason: odd);
      expect(isNewer('9.9.9', than: odd), isFalse, reason: odd);
    }
  });
}
