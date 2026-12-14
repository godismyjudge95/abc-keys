import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'theme.dart';

enum _Shape { ribbon, dot, star }

class _Particle {
  _Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.angle,
    required this.spin,
    required this.size,
    required this.color,
    required this.shape,
    required this.life,
    required this.gravity,
    required this.drag,
  });

  double x, y, vx, vy, angle;
  final double spin, size, life, gravity, drag;
  final Color color;
  final _Shape shape;
  double age = 0;
}

/// Confetti and sparkles share one simulation. Its numbers are in Galaxy S8 pixels; [_px] turns them into logical
/// pixels, so a burst looks the same on the phone and on any scaled screen.
class ParticleField extends ChangeNotifier {
  ParticleField([Random? random]) : _random = random ?? Random();

  final Random _random;
  final _particles = <_Particle>[];

  static const _px = 1 / 2.625;

  bool get isEmpty => _particles.isEmpty;

  void confetti(Size area) {
    for (var i = 0; i < 70; i++) {
      _particles.add(_cannon(Offset(0, area.height), -60));
      _particles.add(_cannon(Offset(area.width, area.height), -120));
    }
    for (var i = 0; i < 60; i++) {
      _particles.add(
        _Particle(
          x: _random.nextDouble() * area.width,
          y: -_random.nextDouble() * area.height * 0.5,
          vx: _range(-60, 60) * _px,
          vy: _range(120, 320) * _px,
          angle: _range(0, 360),
          spin: _range(-400, 400),
          size: _range(14, 26) * _px,
          color: Palette.confetti[_random.nextInt(Palette.confetti.length)],
          shape: _random.nextInt(4) == 0 ? _Shape.star : _Shape.ribbon,
          life: 3.6,
          gravity: 260 * _px,
          drag: 0.4,
        ),
      );
    }
    notifyListeners();
  }

  void sparkle(Offset center) {
    for (var i = 0; i < 18; i++) {
      final a = i / 18 * 2 * pi + _range(-0.15, 0.15);
      final speed = _range(380, 720) * _px;
      _particles.add(
        _Particle(
          x: center.dx,
          y: center.dy,
          vx: cos(a) * speed,
          vy: sin(a) * speed,
          angle: _range(0, 360),
          spin: _range(-300, 300),
          size: _range(16, 30) * _px,
          color: i % 3 == 0 ? Palette.star : Palette.white,
          shape: i.isEven ? _Shape.star : _Shape.dot,
          life: 0.8,
          gravity: 200 * _px,
          drag: 3.5,
        ),
      );
    }
    notifyListeners();
  }

  _Particle _cannon(Offset origin, double aim) {
    final a = (aim + _range(-18, 18)) * pi / 180;
    final speed = _range(900, 1500) * _px;
    return _Particle(
      x: origin.dx,
      y: origin.dy,
      vx: cos(a) * speed,
      vy: sin(a) * speed,
      angle: _range(0, 360),
      spin: _range(-600, 600),
      size: _range(14, 26) * _px,
      color: Palette.confetti[_random.nextInt(Palette.confetti.length)],
      shape: _random.nextInt(5) == 0 ? _Shape.dot : _Shape.ribbon,
      life: 3.4,
      gravity: 900 * _px,
      drag: 1.2,
    );
  }

  void _step(double dt) {
    _particles.removeWhere((p) {
      p.age += dt;
      if (p.age >= p.life) return true;
      final damping = 1 - p.drag * dt;
      p.vx *= damping;
      p.vy = p.vy * damping + p.gravity * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.angle += p.spin * dt;
      return false;
    });
  }

  void _paint(Canvas canvas) {
    final paint = Paint();
    for (final p in _particles) {
      paint.color = p.color.withValues(alpha: ((p.life - p.age) / 0.4).clamp(0, 1));
      canvas
        ..save()
        ..translate(p.x, p.y)
        ..rotate(p.angle * pi / 180);
      switch (p.shape) {
        case _Shape.ribbon:
          final flutter = max(cos(p.angle * 0.05).abs(), 0.2);
          canvas.drawRect(Rect.fromLTWH(-p.size / 2, -p.size * flutter / 4, p.size, p.size * flutter / 2), paint);
        case _Shape.dot:
          canvas.drawCircle(Offset.zero, p.size / 3, paint);
        case _Shape.star:
          canvas.scale(p.size / 2);
          canvas.drawPath(unitStar, paint);
      }
      canvas.restore();
    }
  }

  double _range(double from, double to) => from + _random.nextDouble() * (to - from);
}

/// Draws [field] over everything and steps it on each frame, only while it has particles.
class ParticleLayer extends StatefulWidget {
  const ParticleLayer({super.key, required this.field});

  final ParticleField field;

  @override
  State<ParticleLayer> createState() => _ParticleLayerState();
}

class _ParticleLayerState extends State<ParticleLayer> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  var _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    widget.field.addListener(_burst);
  }

  void _burst() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    final dt = min((elapsed - _last).inMicroseconds / 1e6, 0.05);
    _last = elapsed;
    widget.field._step(dt);
    if (widget.field.isEmpty) _ticker.stop();
    setState(() {});
  }

  @override
  void dispose() {
    widget.field.removeListener(_burst);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _FieldPainter(widget.field), size: Size.infinite),
  );
}

class _FieldPainter extends CustomPainter {
  _FieldPainter(this.field);

  final ParticleField field;

  @override
  void paint(Canvas canvas, Size size) => field._paint(canvas);

  @override
  bool shouldRepaint(_FieldPainter old) => true;
}

/// A five-pointed star of radius 1 around the origin.
final Path unitStar = () {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final r = i.isEven ? 1.0 : 0.45;
    final a = -pi / 2 + i * pi / 5;
    i == 0 ? path.moveTo(cos(a) * r, sin(a) * r) : path.lineTo(cos(a) * r, sin(a) * r);
  }
  return path..close();
}();
