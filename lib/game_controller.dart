import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio/sound_board.dart';
import 'game/clip.dart';
import 'game/game.dart';
import 'game/timing.dart';

/// One reaction to animate; [seq] changes on every reaction so a repeat still replays.
@immutable
final class Pulse {
  const Pulse(this.reaction, this.seq);

  final Reaction? reaction;
  final int seq;
}

/// Runs the game: feeds events to [reduce] and carries out its effects with sound and timers.
final class GameController extends ChangeNotifier {
  GameController(this._state, this._sounds);

  final Sounds _sounds;
  final _random = Random();
  GameState _state;
  var _pulse = const Pulse(null, 0);

  final _quiet = _Wait();
  final _idle = _Wait();
  final _celebration = _Wait();

  GameState get state => _state;

  Pulse get pulse => _pulse;

  /// Greets with a different line than the last launch. The greeting is saved before it plays, so the next launch
  /// picks another one even if this one is cut off.
  static Future<GameController> start(Sounds sounds) async {
    final prefs = SharedPreferencesAsync();
    final hello = nextHello(Hello.values.asNameMap()[await prefs.getString(_lastHello)], Random());
    await prefs.setString(_lastHello, hello.name);
    return GameController(welcome(hello), sounds);
  }

  static const _lastHello = 'last_hello';

  void onEvent(GameEvent event) {
    final transition = reduce(_state, event, _random);
    _state = transition.state;
    transition.effects.forEach(_run);
    notifyListeners();
  }

  /// The app left the screen. Nothing may sound until [onShown], even a party that ends meanwhile. Time off the screen
  /// is not a wait for a press; coming back says the prompt and starts that wait again.
  void onHidden() {
    _idle.cancel();
    _sounds.mute();
  }

  void onShown() {
    _sounds.unmute();
    onEvent(const Resumed());
  }

  void _run(Effect effect) => switch (effect) {
    Play(:final clips) => _sounds.play(clips, (clip) => onEvent(ClipStarted(clip))),
    React(:final reaction) => _pulse = Pulse(reaction, _pulse.seq + 1),
    Settle() => _quiet.start((alive) async {
      await Future<void>.delayed(Timing.quiet);
      if (alive()) await _sounds.done;
      if (alive()) onEvent(const Settled());
    }),
    WatchIdle() => _idle.start((alive) async {
      await _sounds.done;
      if (alive()) await Future<void>.delayed(Timing.idle);
      if (alive()) onEvent(const Idle());
    }),
    Celebrate() => _celebration.start((alive) async {
      await Future<void>.delayed(Timing.celebration);
      if (alive()) await _sounds.done;
      if (alive()) onEvent(const CelebrationFinished());
    }),
  };

  @override
  void dispose() {
    _quiet.cancel();
    _idle.cancel();
    _celebration.cancel();
    _sounds.mute();
    super.dispose();
  }
}

/// A wait that a newer [start] or a [cancel] ends. The body checks `alive()` after each await.
final class _Wait {
  var _run = 0;

  void start(Future<void> Function(bool Function() alive) body) {
    final run = ++_run;
    unawaited(body(() => run == _run));
  }

  void cancel() => _run++;
}
