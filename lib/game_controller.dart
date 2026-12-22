import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio/sound_board.dart';
import 'game/clip.dart';
import 'game/game.dart';
import 'game/progress.dart';
import 'game/timing.dart';
import 'profiles/profiles.dart';

/// One reaction to animate; [seq] changes on every reaction so a repeat still replays.
@immutable
final class Pulse {
  const Pulse(this.reaction, this.seq);

  final Reaction? reaction;
  final int seq;
}

/// Runs the game: feeds events to [reduce] and carries out its effects with sound and timers. It also keeps the
/// children and their progress, and tells the game who plays.
final class GameController extends ChangeNotifier {
  GameController(
    this._state,
    this._sounds, {
    ProfileStore? store,
    List<Profile> profiles = const [],
    Map<String, Progress> progress = const {},
    Day Function()? today,
  }) : _store = store ?? MemoryProfileStore(),
       _profiles = [...profiles],
       _progress = {...progress},
       _today = today ?? _localToday;

  final Sounds _sounds;
  final ProfileStore _store;
  final List<Profile> _profiles;
  final Map<String, Progress> _progress;
  final Day Function() _today;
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
    final store = PrefsProfileStore();
    final profiles = await store.loadProfiles();
    final progress = {for (final it in profiles) it.id: await store.loadProgress(it.id)};
    return GameController(welcome(hello), sounds, store: store, profiles: profiles, progress: progress);
  }

  static const _lastHello = 'last_hello';

  /// The children, in the order they were added.
  List<Profile> get profiles => List.unmodifiable(_profiles);

  Progress progressOf(Profile profile) => _progress[profile.id] ?? const Progress();

  /// The child who plays Sounds and Spell, once chosen.
  Profile? get learner => _profiles.where((it) => it.id == _state.learner?.profileId).firstOrNull;

  void onEvent(GameEvent event) {
    _prepare(event);
    _apply(event);
    notifyListeners();
  }

  void chooseLearner(Profile profile) => onEvent(LearnerChosen(_learnerOf(profile)));

  /// Adds a child with [avatar], which no other child has.
  Profile addProfile(Avatar avatar) {
    final profile = Profile('${avatar.name}-${DateTime.now().microsecondsSinceEpoch}', avatar);
    _profiles.add(profile);
    unawaited(_store.saveProfiles(_profiles));
    notifyListeners();
    return profile;
  }

  void removeProfile(Profile profile) {
    _profiles.remove(profile);
    _progress.remove(profile.id);
    unawaited(_store.saveProfiles(_profiles));
    unawaited(_store.deleteProgress(profile.id));
    if (_state.learner?.profileId == profile.id) _apply(const LearnerRemoved());
    notifyListeners();
  }

  /// The grown-up's level for [profile]. A higher unit the child opened still counts.
  void setUnit(Profile profile, int unit) {
    final progress = progressOf(profile).withManualUnit(unit);
    _save(profile.id, progress);
    if (_state.learner?.profileId == profile.id) _apply(LearnerChosen(_learnerOf(profile)));
    notifyListeners();
  }

  /// With no child yet, Sounds and Spell make one with the fox; with one child, that child plays. The day is counted
  /// again at the start of each round, in case midnight passed.
  void _prepare(GameEvent event) {
    final learner = _state.learner;
    switch (event) {
      case ModeChosen(:final mode) when mode.needsLearner && learner == null && _profiles.length <= 1:
        _apply(LearnerChosen(_learnerOf(_profiles.firstOrNull ?? addProfile(Avatar.fox))));
      case ModeChosen() || PlayAgain() when learner != null && learner.today != _today():
        _apply(LearnerChosen(Learner(learner.profileId, learner.progress, _today())));
      default:
    }
  }

  void _apply(GameEvent event) {
    final transition = reduce(_state, event, _random);
    _state = transition.state;
    transition.effects.forEach(_run);
  }

  Learner _learnerOf(Profile profile) => Learner(profile.id, progressOf(profile), _today());

  void _save(String profileId, Progress progress) {
    _progress[profileId] = progress;
    unawaited(_store.saveProgress(profileId, progress));
  }

  static Day _localToday() {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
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
    SaveProgress(:final profileId, :final progress) => _save(profileId, progress),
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
