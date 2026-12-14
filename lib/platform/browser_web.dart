import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// The browser around the web app.
abstract final class Browser {
  static const available = true;

  /// In Chrome and Edge full screen also locks the keyboard, so Esc and other browser keys stay in the game; holding Esc
  /// still leaves full screen.
  static void toggleFullScreen() {
    final document = web.document;
    if (document.fullscreenElement != null) {
      document.exitFullscreen();
      return;
    }
    document.documentElement?.requestFullscreen().toDart.then((_) => _lockKeyboard(), onError: (_) {});
  }

  /// Opens [url] in a new tab, so the game stays open in this one.
  static void open(String url) => web.window.open(url, '_blank', 'noopener');

  static void _lockKeyboard() {
    final keyboard = (web.window.navigator as _NavigatorWithKeyboard).keyboard;
    keyboard?.lock().toDart.then((_) {}, onError: (_) {});
  }
}

extension type _NavigatorWithKeyboard(JSObject _) implements JSObject {
  external _Keyboard? get keyboard;
}

extension type _Keyboard(JSObject _) implements JSObject {
  external JSPromise<JSAny?> lock();
}
