import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../game/game.dart';
import '../game/keyboard.dart';
import '../game/letter.dart';
import 'theme.dart';

/// A key's size as a fraction of the distance from one key to the next.
const _key = 0.86;
const _pad = 0.35;
const _trayWidth = Keyboard.width - (1 - _key) + 2 * _pad;
const _trayHeight = Keyboard.spaceRow + _key + 2 * _pad;

/// A small keyboard with blank keys under the card, for a child who cannot read the keys yet. It glows over the keys
/// around the hint's letter, then over its key alone, so the child knows where to look on the real keyboard.
/// It takes [share] of [height] while it shows.
class KeyHint extends StatefulWidget {
  const KeyHint({super.key, required this.hint, required this.height});

  final Hint? hint;
  final double height;

  static const share = 0.3;

  @override
  State<KeyHint> createState() => _KeyHintState();
}

class _KeyHintState extends State<KeyHint> with TickerProviderStateMixin {
  /// Keeps drawing the last hint while the keyboard leaves after the letter is found.
  Hint? _last;
  var _visible = false;
  late final _show = AnimationController.unbounded(vsync: this);
  late final _grow = AnimationController.unbounded(vsync: this);
  late final _exact = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  late final _breathe = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));

  static final _open = SpringDescription.withDampingRatio(mass: 1, stiffness: 400, ratio: 0.7);
  static final _pop = SpringDescription.withDampingRatio(mass: 1, stiffness: 400, ratio: 0.45);

  @override
  void initState() {
    super.initState();
    _update();
  }

  @override
  void didUpdateWidget(KeyHint old) {
    super.didUpdateWidget(old);
    _update();
  }

  void _update() {
    final hint = widget.hint;
    if (hint != null) _last = hint;
    if ((hint != null) != _visible) {
      _visible = hint != null;
      if (_visible) {
        _grow.value = 0.6;
        _show.animateWith(SpringSimulation(_open, _show.value, 1, 0));
        _grow.animateWith(SpringSimulation(_pop, _grow.value, 1, 0));
        _breathe.repeat(reverse: true);
      } else {
        _show.animateTo(0, duration: const Duration(milliseconds: 300)).whenComplete(() {
          if (widget.hint == null) _breathe.stop();
        });
      }
    }
    final exact = hint != null && hint.level.index >= HintLevel.key.index;
    exact ? _exact.forward() : _exact.reverse();
  }

  @override
  void dispose() {
    _show.dispose();
    _grow.dispose();
    _exact.dispose();
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _show,
    builder: (context, _) {
      final shown = _show.value.clamp(0.0, 1.2);
      if (shown <= 0.001 || _last == null) return const SizedBox.shrink();
      final hint = _last!;
      return SizedBox(
        height: widget.height * KeyHint.share * shown,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            maxHeight: widget.height * KeyHint.share,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Opacity(
                opacity: shown.clamp(0.0, 1.0),
                child: ScaleTransition(
                  scale: _grow,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: _trayWidth / _trayHeight,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Palette.ink,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 8, offset: Offset(0, 3))],
                        ),
                        child: CustomPaint(painter: _MiniKeyboard(hint, Keyboard.area(hint.letter), _exact, _breathe)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _MiniKeyboard extends CustomPainter {
  _MiniKeyboard(this.hint, this.area, this.exact, this.breathe) : super(repaint: Listenable.merge([exact, breathe]));

  final Hint hint;
  final Set<Letter> area;
  final Animation<double> exact;
  final Animation<double> breathe;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / _trayWidth;
    final exact = Curves.linear.transform(this.exact.value);
    final breathe = 0.55 + 0.45 * Curves.easeInOut.transform(this.breathe.value);
    double glowOf(KeyCap key) => key.letter == hint.letter
        ? 1
        : area.contains(key.letter)
        ? 1 - exact
        : 0;

    // Every halo before any key, so no key covers a neighbour's glow.
    for (final key in Keyboard.keys) {
      final glow = glowOf(key);
      if (glow <= 0) continue;
      final grow = key.letter == hint.letter ? 1 + 0.6 * exact * breathe : 1.0;
      final center = Offset((_pad + key.column + _key / 2) * unit, (_pad + key.row + _key / 2) * unit);
      final radius = unit * 0.95 * grow;
      final alpha = glow * (0.45 + 0.4 * breathe);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Palette.star.withValues(alpha: alpha),
              Palette.star.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }
    for (final key in Keyboard.keys) {
      final glow = glowOf(key);
      final pop = key.letter == hint.letter ? 1 + 0.12 * exact * breathe : 1.0;
      _drawKey(canvas, key.column, key.row, unit, _key * unit, Color.lerp(Palette.white, Palette.star, glow)!, pop);
    }
    _drawKey(
      canvas,
      Keyboard.spaceStart,
      Keyboard.spaceRow,
      unit,
      (Keyboard.spaceEnd - Keyboard.spaceStart - (1 - _key)) * unit,
      Palette.white.withValues(alpha: 0.45),
      1,
    );
  }

  /// A keycap with a darker edge below it, [pop] times its size around its middle.
  void _drawKey(Canvas canvas, double column, int row, double unit, double width, Color color, double pop) {
    final height = _key * unit * pop;
    final popped = width + (pop - 1) * _key * unit;
    final left = (_pad + column) * unit + (width - popped) / 2;
    final top = (_pad + row) * unit + (_key * unit - height) / 2;
    final corner = Radius.circular(unit * 0.18);
    final rect = Rect.fromLTWH(left, top, popped, height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.shift(Offset(0, unit * 0.07)), corner),
      Paint()..color = const Color(0x4D000000),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(rect, corner), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_MiniKeyboard old) => old.hint != hint;
}
