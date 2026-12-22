import 'dart:async';

import 'package:abc_keys/audio/sound_board.dart';
import 'package:abc_keys/game/clip.dart';
import 'package:abc_keys/game/game.dart';
import 'package:abc_keys/game/letter.dart';
import 'package:abc_keys/game/mode.dart';
import 'package:abc_keys/game/timing.dart';
import 'package:abc_keys/game/progress.dart';
import 'package:abc_keys/game_controller.dart';
import 'package:abc_keys/profiles/profiles.dart';
import 'package:flutter_test/flutter_test.dart' hide Retry;

/// Every clip lasts one second.
class _FakeSounds implements Sounds {
  final played = <Clip>[];
  var _queue = Completer<void>()..complete();
  var muted = false;

  static const clipLength = Duration(seconds: 1);

  @override
  Future<void> get done => _queue.future;

  @override
  void play(List<Clip> clips, void Function(Clip) onClipStarted) {
    if (!_queue.isCompleted) _queue.complete();
    final queue = _queue = Completer<void>();
    () async {
      for (final clip in clips) {
        if (muted || queue.isCompleted) break;
        played.add(clip);
        onClipStarted(clip);
        await Future<void>.delayed(clipLength + Timing.gap);
      }
      if (!queue.isCompleted) queue.complete();
    }();
  }

  @override
  void mute() {
    muted = true;
    if (!_queue.isCompleted) _queue.complete();
  }

  @override
  void unmute() => muted = false;
}

void main() {
  late _FakeSounds sounds;
  late GameController game;

  setUp(() {
    sounds = _FakeSounds();
    game = GameController(welcome(Hello.pickAGame), sounds);
  });

  /// Stops the game and runs out the waits it cut off.
  Future<void> finish(WidgetTester t) async {
    game.dispose();
    await t.pump(const Duration(minutes: 1));
  }

  Letter target() => switch (game.state.round) {
    FindItRound(:final target) => target,
    AbcOrderRound(:final next) => next!,
    ExploreRound() || SoundsRound() || SpellRound() => throw StateError('only for Find and A to Z'),
  };

  testWidgets('a wait with no press after the prompt ends shows the area, then the key, and nothing more', (t) async {
    game.onEvent(const ModeChosen(Mode.findIt));
    await t.pump(_FakeSounds.clipLength * 2 + Timing.gap * 2 - const Duration(milliseconds: 1));
    expect(game.state.round.hint, isNull, reason: 'the wait starts when the prompt ends');
    await t.pump(Timing.idle + const Duration(milliseconds: 2));
    expect(game.state.round.hint?.level, HintLevel.area);
    await t.pump(Timing.idle);
    expect(game.state.round.hint?.level, HintLevel.key);
    await t.pump(Timing.idle * 3);
    expect(game.state.round.hint?.level, HintLevel.key);
    await finish(t);
  });

  testWidgets('after a right answer the next prompt waits for the answer clips and the quiet', (t) async {
    game.onEvent(const ModeChosen(Mode.findIt));
    await t.pump(const Duration(seconds: 3));
    final first = target();
    game.onEvent(LetterPressed(first));
    expect(game.state.phase, isA<Settling>());
    await t.pump(Timing.quiet);
    expect(game.state.phase, isA<Settling>(), reason: 'three answer clips are still playing');
    await t.pump(_FakeSounds.clipLength * 3 + Timing.gap * 3);
    expect(game.state.phase, isA<Playing>());
    expect(sounds.played.last, FindLetter(target()));
    expect(target(), isNot(first));
    await finish(t);
  });

  testWidgets('five stars make a party that ends in the play-again question, and a key starts a new round', (t) async {
    game.onEvent(const ModeChosen(Mode.findIt));
    for (var i = 0; i < starsPerParty; i++) {
      await t.pump(const Duration(seconds: 10));
      game.onEvent(LetterPressed(target()));
    }
    expect(game.state.phase, isA<Celebrating>());
    expect(game.pulse.reaction, Reaction.correct);
    await t.pump(Timing.celebration);
    expect(game.state.phase, isA<Celebrating>(), reason: 'the party lasts as long as its clips');
    await t.pump(const Duration(seconds: 2));
    expect(game.state.phase, isA<AskingToPlayAgain>());
    expect(sounds.played.last, isA<Again>());
    game.onEvent(const LetterPressed(Letter.q));
    expect(game.state.phase, isA<Playing>());
    expect((game.state.round as FindItRound).stars, 0);
    await finish(t);
  });

  testWidgets('hiding the app silences it and pauses the wait; showing it says the prompt again', (t) async {
    game.onEvent(const ModeChosen(Mode.abcOrder));
    await t.pump(const Duration(seconds: 1));
    game.onHidden();
    await t.pump(Timing.idle * 3);
    expect(game.state.round.hint, isNull);
    final before = sounds.played.length;
    game.onShown();
    expect(sounds.played.sublist(before), [const FindLetter(Letter.a)]);
    await finish(t);
  });

  group('who plays', () {
    const fox = Profile('fox-1', Avatar.fox);
    const panda = Profile('panda-1', Avatar.panda);
    late MemoryProfileStore store;

    GameController withChildren(List<Profile> profiles, {Map<String, Progress> progress = const {}}) {
      store = MemoryProfileStore(profiles, progress);
      return GameController(
        welcome(Hello.pickAGame),
        sounds,
        store: store,
        profiles: profiles,
        progress: progress,
        today: () => 20000,
      );
    }

    testWidgets('with no child, Sounds makes one with the fox and starts at once', (t) async {
      game = withChildren([]);
      game.onEvent(const ModeChosen(Mode.sounds));
      expect(game.state.round, isA<SoundsRound>());
      expect(game.profiles.single.avatar, Avatar.fox);
      expect(game.learner, game.profiles.single);
      await t.pump();
      expect(store.profiles, game.profiles);
      await finish(t);
    });

    testWidgets('with one child, that child plays with their progress', (t) async {
      game = withChildren([fox], progress: {fox.id: const Progress(manualUnit: 3)});
      game.onEvent(const ModeChosen(Mode.spell));
      expect(game.state.learner?.profileId, fox.id);
      expect(game.state.learner?.progress.unit, 3);
      expect(game.state.round, isA<SpellRound>());
      await finish(t);
    });

    testWidgets('with two children, Owlivia asks who is playing, and a right answer is stored for that child', (
      t,
    ) async {
      game = withChildren([fox, panda]);
      game.onEvent(const ModeChosen(Mode.sounds));
      expect(game.state.phase, const ChoosingLearner(Mode.sounds));
      expect(sounds.played, [Line.whoIsPlaying]);
      game.chooseLearner(panda);
      expect(game.learner, panda);
      final target = (game.state.round as SoundsRound).target!;
      await t.pump(const Duration(seconds: 10));
      game.onEvent(LetterPressed(target.letters.single));
      await t.pump();
      expect(store.progress[panda.id]?.records[SoundItem(target)], isNotNull);
      expect(game.progressOf(panda), store.progress[panda.id]);
      expect(store.progress[fox.id], isNull);
      await finish(t);
    });

    testWidgets('the grown-up sets a level, and removing the child who plays forgets them', (t) async {
      game = withChildren([fox, panda]);
      game.chooseLearner(fox);
      game.setUnit(fox, 4);
      expect(game.state.learner?.progress.unit, 4);
      await t.pump();
      expect(store.progress[fox.id]?.manualUnit, 4);
      game.removeProfile(fox);
      await t.pump();
      expect(game.state.learner, isNull);
      expect(store.profiles, [panda]);
      expect(store.progress[fox.id], isNull);
      final bear = game.addProfile(Avatar.bear);
      await t.pump();
      expect(store.profiles, [panda, bear]);
      await finish(t);
    });
  });
}
