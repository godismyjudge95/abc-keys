import 'dart:async';
import 'dart:math';

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../game/game.dart';
import '../game/mode.dart';
import '../game/phonics.dart';
import '../game_controller.dart';
import 'mode_button.dart';
import 'theme.dart';

final _popSpring = SpringDescription.withDampingRatio(mass: 1, stiffness: 400, ratio: 0.42);

/// Three pictures with 1 2 3 badges. In the read form the word is written big above them, in lowercase as in books;
/// in the listen form it is only heard. A wrong pick shakes its picture; the right one pops and shows the word under it.
class WordsCard extends StatefulWidget {
  const WordsCard({super.key, required this.round, required this.pulse, required this.onPicked});

  final WordsRound round;
  final Pulse pulse;
  final ValueChanged<int> onPicked;

  @override
  State<WordsCard> createState() => _WordsCardState();
}

class _WordsCardState extends State<WordsCard> with TickerProviderStateMixin {
  late final _wiggle = AnimationController.unbounded(vsync: this);
  late final _pop = AnimationController.unbounded(vsync: this, value: 1);

  @override
  void didUpdateWidget(WordsCard old) {
    super.didUpdateWidget(old);
    if (widget.pulse.seq == old.pulse.seq) return;
    if (widget.pulse.reaction == Reaction.wrong) unawaited(_shake());
    if (widget.pulse.reaction == Reaction.correct) {
      _pop
        ..value = 0.8
        ..animateWith(SpringSimulation(_popSpring, 0.8, 1, 0));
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
    return DecoratedBox(
      decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(36), boxShadow: [shadow(10)]),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, card) {
            final written = card.maxHeight * 0.26;
            return Column(
              children: [
                if (round.form == WordsForm.read) ...[
                  SizedBox(
                    height: written,
                    child: FittedBox(child: Label(round.word.word.text, size: 80, color: Palette.ink)),
                  ),
                  const SizedBox(height: 12),
                ],
                Expanded(
                  child: Row(
                    children: [
                      for (final (i, choice) in round.choices.indexed) ...[
                        if (i > 0) const SizedBox(width: 12),
                        Expanded(child: _choice(round, i, choice)),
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

  Widget _choice(WordsRound round, int index, SpellWord choice) {
    final right = round.done && choice == round.word;
    final color = Mode.words.color;
    final tile = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => widget.onPicked(index),
        child: Container(
          decoration: BoxDecoration(
            color: right ? color.withValues(alpha: 0.12) : Palette.skyTop.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: right ? color : const Color(0x00000000), width: 4),
          ),
          padding: const EdgeInsets.all(8),
          child: LayoutBuilder(
            builder: (context, tile) {
              final label = min(34.0, tile.maxHeight * 0.2);
              return Stack(
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox.square(
                        dimension: min(tile.maxWidth, tile.maxHeight - label),
                        child: Picture(choice.word),
                      ),
                      SizedBox(
                        height: label,
                        child: right
                            ? ScaleTransition(
                                scale: _pop,
                                child: Label(choice.word.text, size: label, color: Palette.ink),
                              )
                            : null,
                      ),
                    ],
                  ),
                  Positioned(left: 0, top: 0, child: _Badge(index + 1, color: color)),
                ],
              );
            },
          ),
        ),
      ),
    );
    if (choice != round.picked || right) return tile;
    return AnimatedBuilder(
      animation: _wiggle,
      builder: (context, child) => Transform.translate(offset: Offset(_wiggle.value, 0), child: child),
      child: tile,
    );
  }
}

/// The number key that picks a picture.
class _Badge extends StatelessWidget {
  const _Badge(this.number, {required this.color});

  final int number;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 30,
    height: 30,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle, boxShadow: [shadow(2)]),
    child: Label('$number', size: 18, color: Palette.white),
  );
}
