import 'dart:async';

import 'package:flutter/services.dart';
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

  /// How many clip files download at once.
  static const _fetchLanes = 8;

  final Map<Clip, AudioSource> _sources;
  SoundHandle? _playing;
  var _muted = false;

  /// Set while the audio device settles after [unmute] started it again.
  Future<void>? _settling;

  var _queue = Completer<void>()..complete();

  /// Starts the audio engine and loads every clip. [onProgress] gets the share loaded, from 0 to 1.
  static Future<SoundBoard> load({required void Function(double) onProgress}) async {
    final soloud = SoLoud.instance;
    if (!soloud.isInitialized) await soloud.init();
    _keepDeviceRunning(true);
    // On the web each file is a network round trip, so the files download [_fetchLanes] at a time: each download
    // starts when the one [_fetchLanes] places before it ends. The engine still takes them one at a time, as on the
    // web many engine loads at once never finish.
    final paths = [for (final clip in Clip.all) 'assets/audio/${clip.rawName}.wav'];
    final files = <Future<ByteData>>[];
    for (final (i, path) in paths.indexed) {
      final turn = i < _fetchLanes ? Future<void>.value() : files[i - _fetchLanes];
      files.add(turn.then((_) => rootBundle.load(path))..ignore());
    }
    final sources = <Clip, AudioSource>{};
    for (final (i, clip) in Clip.all.indexed) {
      final file = await files[i];
      sources[clip] = await soloud.loadMem(paths[i], file.buffer.asUint8List(file.offsetInBytes, file.lengthInBytes));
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
      if (_settling case final settling?) await settling;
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
    _keepDeviceRunning(false);
  }

  @override
  void unmute() {
    _muted = false;
    _keepDeviceRunning(true);
    late final Future<void> settling;
    settling = Future<void>.delayed(Timing.deviceStart, () {
      if (identical(_settling, settling)) _settling = null;
    });
    _settling = settling;
  }

  /// By default the engine stops the audio device after half a second of silence, and the next clip starts it again. On
  /// Android 10 and older, miniaudio's OpenSL backend plays one buffer twice after a restart, so the clip says its start
  /// twice ("what what starts with"). So the device runs all the time the game is on the screen, and stops while it is
  /// not, to save the battery. After that stop, [_settling] lets the doubled buffer be silence.
  static void _keepDeviceRunning(bool keep) => SoLoud.instance.setAudioDeviceIdleTimeout(keep ? null : Duration.zero);

  void _stop() {
    if (!_queue.isCompleted) _queue.complete();
    final playing = _playing;
    if (playing != null) SoLoud.instance.stop(playing);
    _playing = null;
  }
}
