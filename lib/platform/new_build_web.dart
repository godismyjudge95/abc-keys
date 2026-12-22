import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../update/web_build.dart';

/// Reloads the page when the site has a newer build, so a tab left open does not keep an old one.
abstract final class NewBuild {
  static const checkEvery = Duration(minutes: 30);

  /// Every [checkEvery], and when the tab shows again, fetches index.html and reloads if it loads another build than
  /// this page. Only while [idle] says a reload loses nothing, such as on the start screen.
  static void watch({required bool Function() idle}) {
    final running = web.document.querySelector('base')?.getAttribute('href');
    if (running == null) return;
    Future<void> check() async {
      if (!idle()) return;
      try {
        final init = web.RequestInit(cache: 'no-store');
        final response = await web.window.fetch(web.window.location.pathname.toJS, init).toDart;
        if (!response.ok) return;
        final served = buildPathOf((await response.text().toDart).toDart);
        if (served != null && served != running && idle()) web.window.location.reload();
      } catch (_) {
        // Offline or a server error: tried again at the next check.
      }
    }

    Timer.periodic(checkEvery, (_) => unawaited(check()));
    web.document.addEventListener(
      'visibilitychange',
      (web.Event _) {
        if (web.document.visibilityState == 'visible') unawaited(check());
      }.toJS,
    );
  }
}
