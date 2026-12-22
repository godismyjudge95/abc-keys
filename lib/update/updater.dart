import 'package:flutter/foundation.dart';

import 'release.dart';
import 'version.dart';

/// What the updater needs from the phone: its version, the network and the package installer.
abstract interface class UpdatePlatform {
  Future<String> installedVersion();

  /// The Location header of GitHub's redirect from [latestReleaseUrl], or null if it sent none.
  Future<String?> latestReleaseLocation();

  /// Downloads [url] to the one file that [install] installs, telling how much has come, from 0 to 1.
  Future<void> download(Uri url, void Function(double share) onProgress);

  /// Whether the phone lets this app open the package installer ("install unknown apps").
  Future<bool> canInstall();

  /// Opens the phone's "install unknown apps" setting for this app.
  Future<void> openInstallSettings();

  /// Opens the package installer for the downloaded APK.
  Future<void> install();
}

enum UpdateStep { idle, needsPermission, downloading, failed }

/// Knows whether a newer release is out, and installs it when a grown-up asks.
final class Updater extends ChangeNotifier {
  Updater(this._platform, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  /// The most often [check] asks GitHub.
  static const checkEvery = Duration(hours: 1);

  final UpdatePlatform _platform;
  final DateTime Function() _now;
  DateTime? _lastCheck;
  Release? _available;
  var _step = UpdateStep.idle;
  var _progress = 0.0;

  /// A release newer than this app, or null.
  Release? get available => _available;
  UpdateStep get step => _step;

  /// How much of the APK has come while [step] is downloading, from 0 to 1.
  double get progress => _progress;

  /// Asks GitHub for the latest release, at most once every [checkEvery]. With no network or an error it keeps what it
  /// knew and says nothing.
  Future<void> check() async {
    final now = _now();
    final last = _lastCheck;
    if (last != null && now.difference(last) < checkEvery) return;
    _lastCheck = now;
    try {
      final installed = await _platform.installedVersion();
      final release = releaseFromLocation(await _platform.latestReleaseLocation());
      final newer = release != null && isNewer(release.version, than: installed) ? release : null;
      if (newer != _available) {
        _available = newer;
        notifyListeners();
      }
    } catch (_) {
      // Tried again at the next check.
    }
  }

  /// Downloads the newer release and opens the package installer for it. If the phone does not let this app install
  /// apps, it opens that setting instead, and the grown-up asks again after turning it on.
  Future<void> install() async {
    final release = _available;
    if (release == null || _step == UpdateStep.downloading) return;
    try {
      if (!await _platform.canInstall()) {
        _set(UpdateStep.needsPermission);
        await _platform.openInstallSettings();
        return;
      }
      _progress = 0;
      _set(UpdateStep.downloading);
      await _platform.download(release.apk, (share) {
        _progress = share;
        notifyListeners();
      });
      _set(UpdateStep.idle);
      await _platform.install();
    } catch (_) {
      _set(UpdateStep.failed);
    }
  }

  void _set(UpdateStep step) {
    _step = step;
    notifyListeners();
  }
}
