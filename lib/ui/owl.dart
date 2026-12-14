import 'dart:async';
import 'dart:math';

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:rive/rive.dart' as rive;

enum Mood { idle, happy, wrong, wave, dance }

/// Everything specific to the character file, so a different character is a change here only.
abstract final class Character {
  /// "Owly - interactive owl mascot with 10 moods" by charmotion, CC BY 4.0.
  static const asset = 'assets/owly.riv';
  static const _artboard = 'Character';
  static const _stateMachine = 'CharacterStateMachine';
  static const _moodInput = 'mood';
  static const _accentsInput = 'accents';

  /// The owl fills about two thirds of its square artboard. It is drawn [_zoom] times its slot and shifted, as
  /// fractions of that drawing, so the owl itself fills the slot, stands on the card's baseline and sits close to the card.
  static const _zoom = 1.25;
  static const _shiftLeft = 0.064;
  static const _shiftDown = 0.12;

  /// How far left of its slot's middle the character stands, as a fraction of the slot's width.
  static const lean = _zoom * _shiftLeft;

  static Future<rive.File> load() async => (await rive.File.asset(asset, riveFactory: rive.Factory.rive))!;

  /// Values of the file's `mood` input: 0 idle, 1 happy, 2 wave, 3 thinking, 4 sad, 5 loading, 6 listening,
  /// 7 talking, 8 sleeping, 9 attention. Wrong is "attention", not "sad": a miss should not look like a scolding.
  static double _mood(Mood mood) => switch (mood) {
    Mood.idle => 0,
    Mood.happy || Mood.dance => 1,
    Mood.wave => 2,
    Mood.wrong => 9,
  };

  /// The accents are the marks drawn around Owly. Wrong hides them, so "attention" has no alarming "!".
  static bool _accents(Mood mood) => mood != Mood.wrong;
}

/// Turns of a "no, not that one" head shake, as fractions of [_shakeDegrees].
const _shakeTurns = [-1.0, 1.0, -0.75, 0.75, -0.35, 0.0];
const _shakeDegrees = 16.0;
const _shakeStep = Duration(milliseconds: 95);
const _hopHeight = 28.0;

/// The game's friend. Wrong shakes the head; a new [cue] replays the shake, so two wrong answers in a row shake twice.
/// Dance hops until the mood changes. [onTap] lets a mouse or finger ask Owly to say the prompt again.
class Owl extends StatefulWidget {
  const Owl({super.key, required this.file, required this.mood, this.cue = 0, this.onTap});

  final rive.File file;
  final Mood mood;
  final int cue;
  final VoidCallback? onTap;

  @override
  State<Owl> createState() => _OwlState();
}

class _OwlState extends State<Owl> with TickerProviderStateMixin {
  late final rive.RiveWidgetController _controller;
  // The file has state machine inputs, not view models, so the input API is the way to set its mood.
  // ignore: deprecated_member_use
  late final rive.NumberInput? _moodInput;
  // ignore: deprecated_member_use
  late final rive.BooleanInput? _accentsInput;
  late final _shake = AnimationController.unbounded(vsync: this);
  late final _hop = AnimationController.unbounded(vsync: this);

  @override
  void initState() {
    super.initState();
    _controller = rive.RiveWidgetController(
      widget.file,
      artboardSelector: rive.ArtboardSelector.byName(Character._artboard),
      stateMachineSelector: rive.StateMachineSelector.byName(Character._stateMachine),
    );
    // ignore: deprecated_member_use
    _moodInput = _controller.stateMachine.number(Character._moodInput);
    // ignore: deprecated_member_use
    _accentsInput = _controller.stateMachine.boolean(Character._accentsInput);
    _apply();
  }

  @override
  void didUpdateWidget(Owl old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood || old.cue != widget.cue) _apply(moodChanged: old.mood != widget.mood);
  }

  void _apply({bool moodChanged = true}) {
    _moodInput?.value = Character._mood(widget.mood);
    _accentsInput?.value = Character._accents(widget.mood);
    unawaited(_shakeHead());
    if (moodChanged) unawaited(_dance());
  }

  Future<void> _shakeHead() async {
    final turns = widget.mood == Mood.wrong ? [..._shakeTurns, 0.0] : [0.0];
    try {
      for (final turn in turns) {
        await _shake.animateTo(turn * _shakeDegrees, duration: _shakeStep);
      }
    } on TickerCanceled {
      return;
    }
  }

  Future<void> _dance() async {
    try {
      while (mounted && widget.mood == Mood.dance) {
        await _hop.animateTo(1, duration: const Duration(milliseconds: 260), curve: Curves.fastOutSlowIn);
        await _hop.animateWith(SpringSimulation(_bounce, _hop.value, 0, _hop.velocity));
      }
      if (mounted) await _hop.animateTo(0, duration: const Duration(milliseconds: 200));
    } on TickerCanceled {
      return;
    }
  }

  static final _bounce = SpringDescription.withDampingRatio(mass: 1, stiffness: 1500, ratio: 0.45);

  @override
  void dispose() {
    _shake.dispose();
    _hop.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, slot) {
      final width = slot.maxWidth * Character._zoom;
      final height = slot.maxHeight * Character._zoom;
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: widget.onTap,
        child: MouseRegion(
          cursor: widget.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
          child: OverflowBox(
            maxWidth: width,
            maxHeight: height,
            alignment: Alignment.bottomCenter,
            child: AnimatedBuilder(
              animation: Listenable.merge([_shake, _hop]),
              builder: (context, child) => Transform(
                alignment: Alignment.bottomCenter,
                transform:
                    Matrix4.translationValues(
                        -Character._shiftLeft * width,
                        Character._shiftDown * height - _hop.value * _hopHeight,
                        0,
                      )
                      ..setEntry(3, 2, 0.0012)
                      ..rotateY(_shake.value * pi / 180),
                child: child,
              ),
              child: rive.RiveWidget(controller: _controller, fit: rive.Fit.contain, alignment: Alignment.bottomCenter),
            ),
          ),
        ),
      );
    },
  );
}
