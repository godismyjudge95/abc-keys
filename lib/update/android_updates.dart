import 'dart:io';

import 'package:flutter/services.dart';

import 'release.dart';
import 'updater.dart';

/// The phone side of updates: MainActivity's channel for the version and the installer, and dart:io for the network.
final class AndroidUpdates implements UpdatePlatform {
  static const _channel = MethodChannel('app.abckeys/update');

  @override
  Future<String> installedVersion() async => (await _channel.invokeMethod<String>('version'))!;

  /// Reads the redirect itself, not the page it leads to: github.com has no API rate limit for it.
  @override
  Future<String?> latestReleaseLocation() => _withClient((client) async {
    final request = await client.getUrl(latestReleaseUrl);
    request.followRedirects = false;
    final response = await request.close();
    await response.drain<void>();
    if (!response.isRedirect) throw HttpException('GitHub said ${response.statusCode}', uri: latestReleaseUrl);
    return response.headers.value(HttpHeaders.locationHeader);
  }).timeout(const Duration(seconds: 15));

  @override
  Future<void> download(Uri url, void Function(double share) onProgress) => _withClient((client) async {
    final file = File((await _channel.invokeMethod<String>('updateFile'))!);
    final response = await (await client.getUrl(url)).close();
    if (response.statusCode != HttpStatus.ok) throw HttpException('GitHub said ${response.statusCode}', uri: url);
    final total = response.contentLength;
    var received = 0;
    final sink = file.openWrite();
    try {
      // A download that stalls fails, so the grown-up can try again.
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress(received / total);
      }
    } finally {
      await sink.close();
    }
  });

  @override
  Future<bool> canInstall() async => (await _channel.invokeMethod<bool>('canInstall'))!;

  @override
  Future<void> openInstallSettings() => _channel.invokeMethod<void>('openInstallSettings');

  @override
  Future<void> install() => _channel.invokeMethod<void>('install');

  static Future<T> _withClient<T>(Future<T> Function(HttpClient client) use) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      return await use(client);
    } finally {
      client.close(force: true);
    }
  }
}
