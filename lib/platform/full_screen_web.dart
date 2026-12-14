import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Full screen in the browser. In Chrome and Edge it also locks the keyboard, so Esc and other browser keys stay in the
/// game; holding Esc still leaves full screen.
abstract final class FullScreen {
  static const available = true;

  static void toggle() {
    final document = web.document;
    if (document.fullscreenElement != null) {
      document.exitFullscreen();
      return;
    }
    document.documentElement?.requestFullscreen().toDart.then((_) => _lockKeyboard(), onError: (_) {});
  }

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
