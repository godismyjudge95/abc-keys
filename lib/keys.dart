import 'package:flutter/services.dart';

import 'game/game.dart';
import 'game/letter.dart';

/// The game event for a key going down, or null when the key means nothing to the game. A held key, or a key with
/// Ctrl, Alt or Meta, is not a game key.
GameEvent? gameEventFor(KeyEvent event, {required bool withShortcutModifier}) {
  if (event is! KeyDownEvent || withShortcutModifier) return null;
  final offset = event.logicalKey.keyId - LogicalKeyboardKey.keyA.keyId;
  if (offset >= 0 && offset < Letter.values.length) return LetterPressed(Letter.values[offset]);
  if (_repeatKeys.contains(event.logicalKey)) return const Repeat();
  final choice = _choiceKeys[event.logicalKey];
  if (choice != null) return ChoicePicked(choice);
  return null;
}

final _repeatKeys = {LogicalKeyboardKey.space, LogicalKeyboardKey.enter, LogicalKeyboardKey.numpadEnter};

/// 1, 2 and 3, on the top row or the number pad, pick the Words pictures with those badges.
final _choiceKeys = {
  LogicalKeyboardKey.digit1: 0,
  LogicalKeyboardKey.digit2: 1,
  LogicalKeyboardKey.digit3: 2,
  LogicalKeyboardKey.numpad1: 0,
  LogicalKeyboardKey.numpad2: 1,
  LogicalKeyboardKey.numpad3: 2,
};

/// Every other key stays in the game, so mashing can never leave or open anything. These keep working: the phone's back
/// and volume buttons, and the browser's full screen (F11) and tools (F12).
bool leftToSystem(LogicalKeyboardKey key) => _systemKeys.contains(key);

final _systemKeys = {
  LogicalKeyboardKey.goBack,
  LogicalKeyboardKey.audioVolumeUp,
  LogicalKeyboardKey.audioVolumeDown,
  LogicalKeyboardKey.audioVolumeMute,
  LogicalKeyboardKey.power,
  LogicalKeyboardKey.f11,
  LogicalKeyboardKey.f12,
};
