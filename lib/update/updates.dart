import 'package:flutter/foundation.dart';

import 'android_updates.dart';
import 'updater.dart';

/// A version to pretend is out, for a look at the update screens in a debug build:
/// `flutter run --dart-define=ABC_FAKE_UPDATE=2.9.0`. A release build ignores it.
const _fakeVersion = String.fromEnvironment('ABC_FAKE_UPDATE');

/// The updater for this device, or null where the app does not update itself: the web page loads the newest build by
/// itself.
Updater? updaterForThisDevice() {
  if (kDebugMode && _fakeVersion.isNotEmpty) return Updater(_FakeUpdates(_fakeVersion));
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  return Updater(AndroidUpdates());
}

final class _FakeUpdates implements UpdatePlatform {
  _FakeUpdates(this.version);

  final String version;

  @override
  Future<String> installedVersion() async => '0.0.0';

  @override
  Future<String> latestReleaseJson() async =>
      '{"tag_name": "v$version", "draft": false, "prerelease": false, '
      '"assets": [{"name": "abc-keys.apk", "browser_download_url": "https://example.com/abc-keys.apk"}]}';

  @override
  Future<void> download(Uri url, void Function(double share) onProgress) async {
    for (var i = 1; i <= 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      onProgress(i / 20);
    }
  }

  @override
  Future<bool> canInstall() async => true;

  @override
  Future<void> openInstallSettings() async {}

  @override
  Future<void> install() async {}
}
