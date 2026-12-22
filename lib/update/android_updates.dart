import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'updater.dart';

/// The phone side of updates: MainActivity's channel for the version and the installer, and dart:io for the network.
final class AndroidUpdates implements UpdatePlatform {
  static const _channel = MethodChannel('app.abckeys/update');
  static final _latest = Uri.parse('https://api.github.com/repos/godismyjudge95/abc-keys/releases/latest');

  @override
  Future<String> installedVersion() async => (await _channel.invokeMethod<String>('version'))!;

  @override
  Future<String> latestReleaseJson() => _withClient((client) async {
    final request = await client.getUrl(_latest);
    request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) throw HttpException('GitHub said ${response.statusCode}', uri: _latest);
    return response.transform(utf8.decoder).join();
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
