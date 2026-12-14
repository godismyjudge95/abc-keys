import 'dart:async';

import 'package:flutter_soloud/flutter_soloud.dart';

import '../game/clip.dart';
import '../game/timing.dart';

/// The game's one sound channel.
abstract interface class Sounds {
  /// Completes after the last clip of the latest [play] and its gap, or when a later [play] or [mute] cuts it off.
  Future<void> get done;

  /// Plays [clips] one after another and calls [onClipStarted] as each starts. While muted it plays nothing.
  void play(List<Clip> clips, void Function(Clip) onClipStarted);

  /// Cuts off the queue and drops every [play] until [unmute].
  void mute();

  void unmute();
}

/// Every [Clip], loaded once, played with flutter_soloud.
final class SoundBoard implements Sounds {
  SoundBoard._(this._sources);

  final Map<Clip, AudioSource> _sources;
  SoundHandle? _playing;
  var _muted = false;

  var _queue = Completer<void>()..complete();

  /// Starts the audio engine and loads every clip. [onProgress] gets the share loaded, from 0 to 1.
  static Future<SoundBoard> load({required void Function(double) onProgress}) async {
    final soloud = SoLoud.instance;
    if (!soloud.isInitialized) await soloud.init();
    // One at a time: on the web, many loads at once never finish.
    final sources = <Clip, AudioSource>{};
    for (final (i, clip) in Clip.all.indexed) {
      sources[clip] = await soloud.loadAsset('assets/audio/${clip.rawName}.wav');
      onProgress((i + 1) / Clip.all.length);
    }
    return SoundBoard._(sources);
  }

  @override
  Future<void> get done => _queue.future;

  @override
  void play(List<Clip> clips, void Function(Clip) onClipStarted) {
    _stop();
    final queue = _queue = Completer<void>();
    () async {
      for (final clip in clips) {
        if (_muted || queue.isCompleted) break;
        final source = _sources[clip]!;
        _playing = SoLoud.instance.play(source);
        onClipStarted(clip);
        await Future<void>.delayed(SoLoud.instance.getLength(source) + Timing.gap);
      }
      if (!queue.isCompleted) queue.complete();
    }();
  }

  @override
  void mute() {
    _muted = true;
    _stop();
  }

  @override
  void unmute() => _muted = false;

  void _stop() {
    if (!_queue.isCompleted) _queue.complete();
    final playing = _playing;
    if (playing != null) SoLoud.instance.stop(playing);
    _playing = null;
  }
}
