import 'dart:async';

import '../game/game.dart';
import '../game/timing.dart';

/// Lets single key presses through and holds back mashing. A key waits [Timing.mashWindow] before it counts. When
/// another key comes in that time, both are a mash: the game gets [Mashing] instead, for that key and for every key
/// after it until the keyboard has been quiet for [Timing.quiet]. The next single key then counts again.
final class KeyGate {
  KeyGate(this._send);

  final void Function(GameEvent) _send;
  GameEvent? _held;
  Timer? _window;
  Timer? _mash;

  void press(GameEvent event) {
    if (_mash != null || _held != null) return _mashing();
    _held = event;
    _window = Timer(Timing.mashWindow, () {
      final held = _held;
      _held = null;
      if (held != null) _send(held);
    });
  }

  void _mashing() {
    _window?.cancel();
    _held = null;
    _mash?.cancel();
    _mash = Timer(Timing.quiet, () => _mash = null);
    _send(const Mashing());
  }

  void dispose() {
    _window?.cancel();
    _mash?.cancel();
  }
}
