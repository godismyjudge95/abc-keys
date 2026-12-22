import 'dart:async';
import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:rive/rive.dart' as rive;

import '../game/game.dart';
import '../game/letter.dart';
import '../game/mode.dart';
import '../game/phonics.dart';
import '../game_controller.dart';
import '../profiles/profiles.dart';
import 'hold_button.dart';
import 'key_hint.dart';
import 'mode_button.dart';
import 'owl.dart';
import 'particles.dart';
import 'theme.dart';

const _owlWidth = 210.0;
const _partyMove = Duration(milliseconds: 500);

/// Owl's square during the party, as a fraction of the play area's height. At its highest, the dance lifts Owl's ears
/// about one square plus the hop above the square's bottom; a bigger square pushes them over the stars.
const _partyOwl = 0.9;

const _moodHold = Duration(milliseconds: 1100);

/// [profiles] are the children to pick from while [ChoosingLearner], and [learner] the one who plays.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.state,
    required this.pulse,
    required this.owl,
    required this.onEvent,
    required this.profiles,
    required this.learner,
    required this.onLearnerChosen,
  });

  final GameState state;
  final Pulse pulse;
  final rive.File owl;
  final ValueChanged<GameEvent> onEvent;
  final List<Profile> profiles;
  final Profile? learner;
  final ValueChanged<Profile> onLearnerChosen;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  final _field = ParticleField();
  final _screen = GlobalKey();
  final _card = GlobalKey();
  var _mood = Mood.idle;
  Timer? _moodReset;
  late final _party = AnimationController(vsync: this, duration: _partyMove);

  @override
  void didUpdateWidget(GameScreen old) {
    super.didUpdateWidget(old);
    final celebrating = widget.state.phase is Celebrating;
    if (celebrating != (old.state.phase is Celebrating)) {
      if (celebrating) {
        _party.animateTo(1, curve: Curves.fastOutSlowIn);
        final size = _screen.currentContext?.size;
        if (size != null) _field.confetti(size);
      } else {
        _party.animateBack(0, curve: Curves.fastOutSlowIn);
      }
    }
    if (widget.pulse.seq != old.pulse.seq) _react(widget.pulse.reaction);
  }

  void _react(Reaction? reaction) {
    if (reaction == null) return;
    if (reaction != Reaction.wrong) _sparkleOnCard();
    setState(() {
      _mood = switch (reaction) {
        // Happy, not straight to idle: leaving the wave for idle can pass through a frown.
        Reaction.correct || Reaction.start => Mood.happy,
        Reaction.wrong => Mood.wrong,
        Reaction.pressed => Mood.idle,
      };
    });
    _moodReset?.cancel();
    _moodReset = Timer(_moodHold, () => setState(() => _mood = Mood.idle));
  }

  void _sparkleOnCard() {
    final card = _card.currentContext?.findRenderObject() as RenderBox?;
    final screen = _screen.currentContext?.findRenderObject() as RenderBox?;
    if (card == null || screen == null || !card.hasSize) return;
    _field.sparkle(card.localToGlobal(card.size.center(Offset.zero), ancestor: screen));
  }

  @override
  void dispose() {
    _moodReset?.cancel();
    _party.dispose();
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final mood = switch (state.phase) {
      Welcome() || Playing() || Settling() => _mood,
      Celebrating() => Mood.dance,
      AskingToPlayAgain() || ChoosingLearner() => Mood.wave,
    };
    final choosing = state.phase is ChoosingLearner;
    final mode = switch (state.phase) {
      ChoosingLearner(:final mode) => mode,
      _ => state.round.mode,
    };
    return Stack(
      key: _screen,
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 84,
                child: _ModeRail(
                  current: mode,
                  onModeChosen: (mode) => widget.onEvent(ModeChosen(mode)),
                  onHome: () => widget.onEvent(const GoHome()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    SizedBox(
                      height: 30,
                      width: double.infinity,
                      child: choosing
                          ? null
                          : _ProgressRow(
                              round: state.round,
                              learner: widget.learner,
                              onLearnerTapped: () => widget.onEvent(const ChangeLearner()),
                            ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(child: LayoutBuilder(builder: (context, area) => _playArea(area.biggest, mood))),
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned.fill(child: ParticleLayer(field: _field)),
      ],
    );
  }

  Widget _playArea(Size area, Mood mood) {
    final state = widget.state;
    return AnimatedBuilder(
      animation: _party,
      builder: (context, _) {
        final p = _party.value;
        final big = area.height * _partyOwl;
        final width = lerpDouble(_owlWidth, big, p)!;
        final height = lerpDouble(area.height, big, p)!;
        final middle = (area.width - big) / 2 + big * Character.lean;
        return Stack(
          children: [
            Positioned.fill(
              right: _owlWidth + 8,
              child: Opacity(
                // Gone before Owl is halfway over it.
                opacity: max(0, 1 - 2 * p),
                child: Column(
                  children: [
                    Expanded(
                      child: SizedBox(
                        width: double.infinity,
                        child: switch ((state.phase, state.round)) {
                          (ChoosingLearner(), _) => _WhoIsPlaying(
                            profiles: widget.profiles,
                            onChosen: widget.onLearnerChosen,
                          ),
                          (AskingToPlayAgain(), _) => _PlayAgainButton(
                            color: state.round.mode.color,
                            onTap: () => widget.onEvent(const PlayAgain()),
                          ),
                          (_, final SpellRound round) => _SpellCard(key: _card, round: round, pulse: widget.pulse),
                          _ => _LetterCard(key: _card, state: state, pulse: widget.pulse),
                        },
                      ),
                    ),
                    KeyHint(hint: state.phase is ChoosingLearner ? null : state.round.hint, height: area.height),
                  ],
                ),
              ),
            ),
            Positioned(
              left: lerpDouble(area.width - _owlWidth, middle, p),
              top: area.height - height,
              width: width,
              height: height,
              child: Owl(
                file: widget.owl,
                mood: mood,
                cue: widget.pulse.seq,
                onTap: () => widget.onEvent(const Repeat()),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The mode buttons, under a faint home button that goes back to the start screen after a long press.
class _ModeRail extends StatelessWidget {
  const _ModeRail({required this.current, required this.onModeChosen, required this.onHome});

  final Mode current;
  final ValueChanged<Mode> onModeChosen;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      HoldButton(label: 'Start screen', icon: _House.new, onHeld: onHome),
      const SizedBox(height: 4),
      for (final (i, mode) in Mode.values.indexed) ...[
        if (i > 0) const SizedBox(height: 8),
        Expanded(
          child: Transform.scale(
            scale: mode == current ? 1 : 0.9,
            child: SizedBox(
              width: double.infinity,
              child: ModeButton(mode: mode, filled: mode == current, iconSize: 26, onTap: () => onModeChosen(mode)),
            ),
          ),
        ),
      ],
    ],
  );
}

class _House extends CustomPainter {
  const _House(this.held);

  final double held;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide / 32;
    final ink = Paint()..color = HoldButton.ink(held);
    canvas
      ..drawPath(
        Path()
          ..moveTo(16 * u, 7 * u)
          ..lineTo(25 * u, 15 * u)
          ..lineTo(7 * u, 15 * u)
          ..close(),
        ink,
      )
      ..drawRect(Rect.fromLTRB(10 * u, 15 * u, 22 * u, 24 * u), ink)
      ..drawRect(Rect.fromLTRB(14 * u, 18 * u, 18 * u, 24 * u), Paint()..color = Palette.white);
  }

  @override
  bool shouldRepaint(_House old) => old.held != held;
}

final _popSpring = SpringDescription.withDampingRatio(mass: 1, stiffness: 400, ratio: 0.42);
final _appearSpring = SpringDescription.withDampingRatio(mass: 1, stiffness: 400, ratio: 0.45);

/// The last answer typed, the first key of a two-letter sound, or what the child is looking for: a "?", or the faint
/// letter once the hint shows it.
/// When the card has a picture, the letter sits next to it.
class _LetterCard extends StatefulWidget {
  const _LetterCard({super.key, required this.state, required this.pulse});

  final GameState state;
  final Pulse pulse;

  @override
  State<_LetterCard> createState() => _LetterCardState();
}

class _LetterCardState extends State<_LetterCard> with TickerProviderStateMixin {
  late final _pop = AnimationController.unbounded(vsync: this, value: 1);
  late final _wiggle = AnimationController.unbounded(vsync: this);

  @override
  void didUpdateWidget(_LetterCard old) {
    super.didUpdateWidget(old);
    if (widget.pulse.seq == old.pulse.seq) return;
    _pop
      ..value = 0.55
      ..animateWith(SpringSimulation(_popSpring, 0.55, 1, 0));
    if (widget.pulse.reaction == Reaction.wrong) unawaited(_shake());
  }

  Future<void> _shake() async {
    try {
      for (final angle in [-6.0, 5.0, -3.0, 2.0, 0.0]) {
        await _wiggle.animateTo(angle, duration: const Duration(milliseconds: 70));
      }
    } on TickerCanceled {
      return;
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    _wiggle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final picture = state.pictured;
    return AnimatedBuilder(
      animation: Listenable.merge([_pop, _wiggle]),
      builder: (context, child) => Transform.rotate(
        angle: _wiggle.value * pi / 180,
        child: Transform.scale(scale: _pop.value, child: child),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: state.shown?.letters.first.color ?? Palette.white,
          borderRadius: BorderRadius.circular(36),
          boxShadow: [shadow(10)],
        ),
        child: LayoutBuilder(
          builder: (context, card) => picture == null
              // The card gets shorter while the keyboard hint shows below it.
              ? Center(
                  child: _CardLetter(state: state, size: min(190, card.maxHeight * 0.75)),
                )
              : Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(child: AspectRatio(aspectRatio: 1, child: Picture(picture))),
                      // "Ww", the widest pair, is about 1.6 times the letter size wide.
                      Expanded(
                        child: Center(
                          child: _CardLetter(state: state, size: (card.maxWidth - 24) / 2 / 1.6),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _CardLetter extends StatelessWidget {
  const _CardLetter({required this.state, required this.size});

  final GameState state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shown = state.shown;
    final round = state.round;
    final hint = round.hint?.revealed;
    // Sounds shows letters as books do, in lowercase.
    final lower = round is SoundsRound;
    if (shown != null) {
      return lower || shown.letters.length > 1
          ? Label(shown.text, size: size, color: Palette.white)
          : _BigLetter(letter: shown.letters.single, color: Palette.white, size: size);
    }
    // The first key of "sh" waits on the card for the second.
    if (round case SoundsRound(:final target?, :final typed) when typed > 0) {
      return Label(target.text.substring(0, typed), size: size, color: target.letters.first.color);
    }
    if (round case SoundsRound(isNew: true, :final target?)) {
      return Label(target.text, size: size, color: target.letters.first.color);
    }
    if (hint != null) {
      return _BigLetter(letter: hint, color: hint.color.withValues(alpha: 0.3), size: size, lowerOnly: lower);
    }
    if (state.round is ExploreRound) return Label('Aa', size: 150, color: Palette.ink.withValues(alpha: 0.12));
    return _Breathing(
      low: 0.92,
      high: 1.08,
      period: const Duration(milliseconds: 800),
      child: Label('?', size: size * 1.05, color: Palette.ink.withValues(alpha: 0.75)),
    );
  }
}

class _BigLetter extends StatelessWidget {
  const _BigLetter({required this.letter, required this.color, required this.size, this.lowerOnly = false});

  final Letter letter;
  final Color color;
  final double size;
  final bool lowerOnly;

  @override
  Widget build(BuildContext context) => lowerOnly
      ? Label(letter.lower, size: size, color: color)
      : FittedBox(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Label(letter.char, size: size, color: color),
              SizedBox(width: size * 0.1),
              Padding(
                padding: EdgeInsets.only(bottom: size * 0.03),
                child: Label(
                  letter.lower,
                  size: size * 0.68,
                  color: color.withValues(alpha: color.a * 0.85),
                ),
              ),
            ],
          ),
        );
}

/// Grows and shrinks between [low] and [high] times its size, forever.
class _Breathing extends StatefulWidget {
  const _Breathing({required this.low, required this.high, required this.period, required this.child});

  final double low, high;
  final Duration period;
  final Widget child;

  @override
  State<_Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<_Breathing> with SingleTickerProviderStateMixin {
  late final _breathe = AnimationController(vsync: this, duration: widget.period)..repeat(reverse: true);

  @override
  void dispose() {
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: Tween(
      begin: widget.low,
      end: widget.high,
    ).animate(CurvedAnimation(parent: _breathe, curve: Curves.easeInOut)),
    child: widget.child,
  );
}

/// A big round button with a replay arrow and no words, for a child who cannot read yet.
class _PlayAgainButton extends StatefulWidget {
  const _PlayAgainButton({required this.color, required this.onTap});

  final Color color;
  final VoidCallback onTap;

  @override
  State<_PlayAgainButton> createState() => _PlayAgainButtonState();
}

class _PlayAgainButtonState extends State<_PlayAgainButton> with SingleTickerProviderStateMixin {
  late final _appear = AnimationController.unbounded(vsync: this, value: 0.4)
    ..animateWith(SpringSimulation(_appearSpring, 0.4, 1, 0));

  @override
  void dispose() {
    _appear.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Center(
      child: ScaleTransition(
        scale: _appear,
        child: _Breathing(
          low: 0.95,
          high: 1.05,
          period: const Duration(milliseconds: 900),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: widget.onTap,
              child: Container(
                width: box.biggest.shortestSide * 0.85,
                height: box.biggest.shortestSide * 0.85,
                decoration: BoxDecoration(
                  color: widget.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Palette.white, width: 6),
                  boxShadow: [shadow(12)],
                ),
                child: const CustomPaint(painter: _ReplayArrow()),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A clockwise arrow around the middle, with its head at the top pointing into the gap.
class _ReplayArrow extends CustomPainter {
  const _ReplayArrow();

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final center = size.center(Offset.zero);
    final radius = side * 0.27;
    final stroke = side * 0.09;
    const start = -30.0;
    const end = 270.0;
    final paint = Paint()..color = Palette.white;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      start * pi / 180,
      (end - start) * pi / 180,
      false,
      Paint()
        ..color = Palette.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
    final outward = Offset(cos(end * pi / 180), sin(end * pi / 180));
    final ahead = Offset(-outward.dy, outward.dx);
    final base = center + outward * radius;
    canvas.drawPath(
      Path()
        ..moveTo(base.dx + ahead.dx * stroke * 1.7, base.dy + ahead.dy * stroke * 1.7)
        ..lineTo(base.dx + outward.dx * stroke * 1.4, base.dy + outward.dy * stroke * 1.4)
        ..lineTo(base.dx - outward.dx * stroke * 1.4, base.dy - outward.dy * stroke * 1.4)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_ReplayArrow old) => false;
}

/// The round's progress. In Sounds and Spell, the child's animal sits at its left; a tap on it picks who plays.
class _ProgressRow extends StatelessWidget {
  const _ProgressRow({required this.round, required this.learner, required this.onLearnerTapped});

  final Round round;
  final Profile? learner;
  final VoidCallback onLearnerTapped;

  @override
  Widget build(BuildContext context) {
    final learner = this.learner;
    if (learner == null || !round.mode.needsLearner) return _Progress(round);
    return Row(
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onLearnerTapped,
            child: Container(
              width: 30,
              height: 30,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(color: Palette.white, shape: BoxShape.circle, boxShadow: [shadow(2)]),
              child: AvatarPicture(learner.avatar),
            ),
          ),
        ),
        Expanded(child: _Progress(round)),
        // Keeps the stars in the middle of the row.
        const SizedBox(width: 30),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.round);

  final Round round;

  @override
  Widget build(BuildContext context) => switch (round) {
    ExploreRound() => const SizedBox.shrink(),
    FindItRound(:final stars) => _Stars(filled: stars, count: starsPerParty),
    SoundsRound(:final index, :final queue) => _Stars(filled: index, count: queue.length),
    SpellRound(:final finished, :final queue) => _Stars(filled: finished, count: queue.length),
    AbcOrderRound(:final done, :final hint) => Row(
      children: [
        for (final letter in Letter.values) ...[
          if (letter.index > 0) const SizedBox(width: 2),
          Expanded(
            child: _ProgressCell(letter: letter, done: letter.index < done, hinted: letter == hint?.revealed),
          ),
        ],
      ],
    ),
  };
}

class _Stars extends StatelessWidget {
  const _Stars({required this.filled, required this.count});

  final int filled;
  final int count;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < count; i++)
        Padding(
          padding: const EdgeInsets.all(2),
          child: AspectRatio(
            aspectRatio: 1,
            child: CustomPaint(painter: _Star(filled: i < filled)),
          ),
        ),
    ],
  );
}

class _ProgressCell extends StatelessWidget {
  const _ProgressCell({required this.letter, required this.done, required this.hinted});

  final Letter letter;
  final bool done;
  final bool hinted;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: done
          ? letter.color
          : hinted
          ? Palette.white
          : Palette.white.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(6),
      border: hinted ? Border.all(color: letter.color, width: 2) : null,
    ),
    alignment: Alignment.center,
    child: Label(letter.char, size: 13, color: done ? Palette.white : Palette.ink.withValues(alpha: hinted ? 1 : 0.35)),
  );
}

class _Star extends CustomPainter {
  const _Star({required this.filled});

  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(r);
    if (filled) {
      canvas.drawPath(unitStar, Paint()..color = Palette.star);
    } else {
      canvas
        ..drawPath(unitStar, Paint()..color = Palette.white.withValues(alpha: 0.7))
        ..drawPath(
          unitStar,
          Paint()
            ..color = Palette.star
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.12,
        );
    }
  }

  @override
  bool shouldRepaint(_Star old) => old.filled != filled;
}

/// One big animal button per child, while Owlivia asks who is playing.
class _WhoIsPlaying extends StatelessWidget {
  const _WhoIsPlaying({required this.profiles, required this.onChosen});

  final List<Profile> profiles;
  final ValueChanged<Profile> onChosen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final perRow = profiles.length <= 3 ? profiles.length : (profiles.length / 2).ceil();
      final rows = (profiles.length / max(perRow, 1)).ceil();
      final size = min(150.0, min((box.maxWidth - 16) / max(perRow, 1), (box.maxHeight - 16) / max(rows, 1)) - 16);
      return Center(
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final profile in profiles)
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => onChosen(profile),
                  child: Container(
                    width: size,
                    height: size,
                    padding: EdgeInsets.all(size * 0.12),
                    decoration: BoxDecoration(color: Palette.white, shape: BoxShape.circle, boxShadow: [shadow(8)]),
                    child: AvatarPicture(profile.avatar),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// The picture of the word to spell, and one box per sound. The box to fill breathes; filled boxes take their letters'
/// colors. A wrong key shakes the box. Once the word is done, it shows whole under the boxes.
class _SpellCard extends StatefulWidget {
  const _SpellCard({super.key, required this.round, required this.pulse});

  final SpellRound round;
  final Pulse pulse;

  @override
  State<_SpellCard> createState() => _SpellCardState();
}

class _SpellCardState extends State<_SpellCard> with TickerProviderStateMixin {
  late final _wiggle = AnimationController.unbounded(vsync: this);
  late final _pop = AnimationController.unbounded(vsync: this, value: 1);

  @override
  void didUpdateWidget(_SpellCard old) {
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
    final word = round.word;
    return DecoratedBox(
      decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(36), boxShadow: [shadow(10)]),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, card) {
            final side = min(card.maxWidth * 0.42, card.maxHeight);
            final room = card.maxWidth - side - 16;
            final letters = word.letters.length;
            // The column is 4.4 units high: the spacer, the boxes, a gap and the word.
            final unit = min(
              min(64.0, card.maxHeight / 4.4),
              (room - 8.0 * (word.boxes.length - 1)) / (letters + 0.4 * word.boxes.length),
            );
            return Row(
              children: [
                SizedBox.square(dimension: side, child: Picture(word.word)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // As high as the word's place below, so the boxes line up with the picture's middle.
                      SizedBox(height: unit * 1.5),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (final (i, box) in word.boxes.indexed) ...[
                            if (i > 0) const SizedBox(width: 8),
                            _box(round, box, _startOf(word, i), unit),
                          ],
                        ],
                      ),
                      SizedBox(height: unit * 0.4),
                      SizedBox(
                        height: unit * 1.1,
                        child: round.done
                            ? ScaleTransition(
                                scale: _pop,
                                child: Label(word.word.text, size: unit * 1.1, color: Palette.ink),
                              )
                            : null,
                      ),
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

  Widget _box(SpellRound round, Grapheme box, int start, double unit) {
    final typed = (round.typed - start).clamp(0, box.text.length);
    final filled = typed == box.text.length;
    final current = !round.done && round.typed >= start && !filled;
    final color = box.letters.first.color;
    final content = Container(
      width: unit * (box.text.length + 0.4),
      height: unit * 1.4,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? color : Palette.white,
        borderRadius: BorderRadius.circular(unit * 0.25),
        border: Border.all(color: filled ? color : Palette.ink.withValues(alpha: current ? 0.6 : 0.25), width: 3),
      ),
      child: typed == 0
          ? null
          : Label(box.text.substring(0, typed), size: unit, color: filled ? Palette.white : Palette.ink),
    );
    if (!current) return content;
    return AnimatedBuilder(
      animation: _wiggle,
      builder: (context, child) => Transform.translate(offset: Offset(_wiggle.value, 0), child: child),
      child: _Breathing(low: 0.96, high: 1.06, period: const Duration(milliseconds: 800), child: content),
    );
  }

  /// The index in the word's letters where box [index] starts.
  static int _startOf(SpellWord word, int index) => word.boxes.take(index).fold(0, (sum, box) => sum + box.text.length);
}
