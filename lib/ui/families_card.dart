import 'dart:async';
import 'dart:math';

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../game/game.dart';
import '../game/letter.dart';
import '../game_controller.dart';
import 'breathing.dart';
import 'mode_button.dart';
import 'theme.dart';

final _popSpring = SpringDescription.withDampingRatio(mass: 1, stiffness: 400, ratio: 0.42);

/// An empty first box and the family's ending, big: "_ a t". Below, the family's pictures, faint until the child makes
/// their words; a word made shows under its picture. The typed letter fills the box until the quiet after it. A letter
/// that makes no word shakes the box.
class FamiliesCard extends StatefulWidget {
  const FamiliesCard({super.key, required this.round, required this.pulse});

  final FamiliesRound round;
  final Pulse pulse;

  @override
  State<FamiliesCard> createState() => _FamiliesCardState();
}

class _FamiliesCardState extends State<FamiliesCard> with TickerProviderStateMixin {
  late final _wiggle = AnimationController.unbounded(vsync: this);
  late final _pop = AnimationController.unbounded(vsync: this, value: 1);

  @override
  void didUpdateWidget(FamiliesCard old) {
    super.didUpdateWidget(old);
    if (widget.pulse.seq == old.pulse.seq) return;
    if (widget.pulse.reaction == Reaction.wrong) unawaited(_shake());
    if (widget.pulse.reaction == Reaction.correct) {
      _pop
        ..value = 0.6
        ..animateWith(SpringSimulation(_popSpring, 0.6, 1, 0));
    }
  }

  Future<void> _shake() async {
    try {
      for (final dx in [-10.0, 9.0, -6.0, 4.0, 0.0]) {
        await _wiggle.animateTo(dx, duration: const Duration(milliseconds: 60));
      }
    } on TickerCanceled {
      return;
    }
  }

  @override
  void dispose() {
    _wiggle.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final round = widget.round;
    final family = round.family;
    final typed = round.typed;
    final made = typed == null ? null : family.wordFor(typed);
    return DecoratedBox(
      decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(36), boxShadow: [shadow(10)]),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, card) {
            final unit = min(64.0, card.maxHeight * 0.22);
            return Column(
              children: [
                SizedBox(
                  height: unit * 1.4,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _firstBox(typed, made != null, unit),
                      for (final spelling in family.rime) ...[
                        SizedBox(width: unit * 0.3),
                        Label(spelling.text, size: unit * 1.2, color: Palette.ink),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: unit * 0.3),
                Expanded(
                  child: Row(
                    children: [
                      for (final (i, word) in family.words.indexed) ...[
                        if (i > 0) const SizedBox(width: 12),
                        Expanded(
                          child: _picture(word, found: round.found.contains(word), latest: word == made),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Breathes while it waits for a letter. A letter that makes a word takes the letter's color.
  Widget _firstBox(Letter? typed, bool makesWord, double unit) {
    final color = typed?.color ?? Palette.ink;
    final box = Container(
      width: unit * 1.3,
      height: unit * 1.4,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: makesWord ? color : Palette.white,
        borderRadius: BorderRadius.circular(unit * 0.25),
        border: Border.all(color: makesWord ? color : Palette.ink.withValues(alpha: 0.6), width: 3),
      ),
      child: typed == null ? null : Label(typed.lower, size: unit, color: makesWord ? Palette.white : Palette.ink),
    );
    if (typed != null) {
      return AnimatedBuilder(
        animation: _wiggle,
        builder: (context, child) => Transform.translate(offset: Offset(_wiggle.value, 0), child: child),
        child: box,
      );
    }
    return Breathing(low: 0.96, high: 1.06, period: const Duration(milliseconds: 800), child: box);
  }

  Widget _picture(Word word, {required bool found, required bool latest}) => LayoutBuilder(
    builder: (context, tile) {
      final label = min(30.0, tile.maxHeight * 0.2);
      final side = min(tile.maxWidth, tile.maxHeight - label);
      final content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox.square(
            dimension: side,
            child: Opacity(opacity: found ? 1 : 0.22, child: Picture(word)),
          ),
          SizedBox(
            height: label,
            child: found ? Label(word.text, size: label, color: Palette.ink) : null,
          ),
        ],
      );
      return latest ? ScaleTransition(scale: _pop, child: content) : content;
    },
  );
}
