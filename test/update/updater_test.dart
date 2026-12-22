import 'package:abc_keys/update/updater.dart';
import 'package:flutter_test/flutter_test.dart';

const _json =
    '{"tag_name": "v2.3.0", "draft": false, "prerelease": false, '
    '"assets": [{"name": "abc-keys.apk", "browser_download_url": "https://example.com/abc-keys.apk"}]}';

final class _Platform implements UpdatePlatform {
  var installed = '2.2.0';
  Object? latest = _json;
  var allowed = true;
  final calls = <String>[];

  @override
  Future<String> installedVersion() async => installed;

  @override
  Future<String> latestReleaseJson() async {
    calls.add('latest');
    final it = latest;
    if (it is String) return it;
    throw it!;
  }

  @override
  Future<void> download(Uri url, void Function(double share) onProgress) async {
    calls.add('download $url');
    onProgress(0.5);
    onProgress(1);
  }

  @override
  Future<bool> canInstall() async => allowed;

  @override
  Future<void> openInstallSettings() async => calls.add('settings');

  @override
  Future<void> install() async => calls.add('install');
}

void main() {
  late _Platform platform;
  late DateTime now;
  late Updater updater;

  setUp(() {
    platform = _Platform();
    now = DateTime(2026, 12, 22, 9);
    updater = Updater(platform, now: () => now);
  });

  test('a newer release is available', () async {
    await updater.check();
    expect(updater.available?.version, '2.3.0');
  });

  test('the same release is not available', () async {
    platform.installed = '2.3.0';
    await updater.check();
    expect(updater.available, isNull);
  });

  test('it asks GitHub at most once an hour', () async {
    await updater.check();
    now = now.add(const Duration(minutes: 59));
    await updater.check();
    expect(platform.calls, ['latest']);
    now = now.add(const Duration(minutes: 1));
    await updater.check();
    expect(platform.calls, ['latest', 'latest']);
  });

  test('a network error keeps what it knew and says nothing', () async {
    await updater.check();
    platform.latest = Exception('no network');
    now = now.add(Updater.checkEvery);
    await updater.check();
    expect(updater.available?.version, '2.3.0');
  });

  test('install downloads the APK, then opens the installer', () async {
    await updater.check();
    await updater.install();
    expect(platform.calls, ['latest', 'download https://example.com/abc-keys.apk', 'install']);
    expect(updater.step, UpdateStep.idle);
  });

  test('without permission to install, install opens the setting and downloads nothing', () async {
    platform.allowed = false;
    await updater.check();
    await updater.install();
    expect(platform.calls, ['latest', 'settings']);
    expect(updater.step, UpdateStep.needsPermission);
  });
}
