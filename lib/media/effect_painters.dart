import 'dart:math' as math;
import 'dart:ui';

import '../domain/visual_effect.dart';

/// Draws an effect's particles at [seconds] into the effect, over a frame
/// of [size], at strength [k] (0–1). The preview paints this live; the
/// export draws one loop of frames with it. Every particle repeats after
/// [overlayLoopSeconds], so the loop is seamless.
void paintOverlay(
  Canvas canvas,
  Size size,
  EffectOverlay overlay,
  double seconds,
  double k,
) {
  if (overlay == EffectOverlay.none || k <= 0) return;
  // Phase through the loop, 0–1.
  final u = (seconds / overlayLoopSeconds) % 1.0;
  final unit = math.min(size.width, size.height);
  final particles = _particles[overlay] ??= _make(overlay);
  final count = math.max(1, (particles.length * (0.3 + 0.7 * k)).round());
  final alpha = 0.4 + 0.6 * k;
  switch (overlay) {
    case EffectOverlay.none:
      return;
    case EffectOverlay.snow:
      final paint = Paint();
      for (final p in particles.take(count)) {
        final y = _fract(p.y + p.cycles * u) * (size.height + 20) - 10;
        final x =
            (p.x + p.sway * math.sin(2 * math.pi * (p.wave * u) + p.phase)) *
            size.width;
        paint.color = Color.fromRGBO(255, 255, 255, p.alpha * alpha);
        canvas.drawCircle(Offset(x, y), p.size * unit, paint);
      }
    case EffectOverlay.rain:
      final paint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1, unit * 0.0025);
      for (final p in particles.take(count)) {
        final len = p.size * size.height;
        final y = _fract(p.y + p.cycles * u) * (size.height + len) - len;
        final x = p.x * size.width + (y / size.height) * size.width * 0.06;
        paint.color = Color.fromRGBO(220, 230, 255, p.alpha * alpha * 0.6);
        canvas.drawLine(Offset(x, y), Offset(x + len * 0.06, y + len), paint);
      }
    case EffectOverlay.fireflies:
      for (final p in particles.take(count)) {
        final x =
            (p.x + p.sway * math.sin(2 * math.pi * p.wave * u + p.phase)) *
            size.width;
        final y =
            (p.y + p.sway * math.cos(2 * math.pi * p.cycles * u + p.phase)) *
            size.height;
        final glow =
            0.5 + 0.5 * math.sin(2 * math.pi * (p.wave + 1) * u + p.phase * 2);
        final r = p.size * unit;
        final center = Offset(x, y);
        canvas.drawCircle(
          center,
          r * 4,
          Paint()
            ..shader = Gradient.radial(center, r * 4, [
              Color.fromRGBO(220, 255, 120, 0.55 * glow * alpha),
              const Color.fromRGBO(220, 255, 120, 0),
            ]),
        );
        canvas.drawCircle(
          center,
          r,
          Paint()..color = Color.fromRGBO(250, 255, 200, glow * alpha),
        );
      }
    case EffectOverlay.bubbles:
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, unit * 0.003);
      final shine = Paint();
      for (final p in particles.take(count)) {
        final r = p.size * unit;
        final y =
            size.height +
            r -
            _fract(p.y + p.cycles * u) * (size.height + 2 * r);
        final x =
            (p.x + p.sway * math.sin(2 * math.pi * p.wave * u + p.phase)) *
            size.width;
        ring.color = Color.fromRGBO(255, 255, 255, 0.6 * alpha);
        canvas.drawCircle(Offset(x, y), r, ring);
        shine.color = Color.fromRGBO(255, 255, 255, 0.5 * alpha);
        canvas.drawCircle(Offset(x - r * 0.35, y - r * 0.35), r * 0.18, shine);
      }
    case EffectOverlay.hearts:
      final paint = Paint();
      for (final p in particles.take(count)) {
        final s = p.size * unit;
        final y =
            size.height +
            s -
            _fract(p.y + p.cycles * u) * (size.height + 2 * s);
        final x =
            (p.x + p.sway * math.sin(2 * math.pi * p.wave * u + p.phase)) *
            size.width;
        paint.color = _heartColors[p.hue % _heartColors.length].withValues(
          alpha: p.alpha * alpha,
        );
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(0.3 * math.sin(2 * math.pi * p.wave * u + p.phase));
        canvas.drawPath(_heart(s), paint);
        canvas.restore();
      }
    case EffectOverlay.confetti:
      final paint = Paint();
      for (final p in particles.take(count)) {
        final s = p.size * unit;
        final y = _fract(p.y + p.cycles * u) * (size.height + 4 * s) - 2 * s;
        final x =
            (p.x + p.sway * math.sin(2 * math.pi * p.wave * u + p.phase)) *
            size.width;
        final turn = 2 * math.pi * p.wave * u + p.phase;
        paint.color = _confettiColors[p.hue % _confettiColors.length]
            .withValues(alpha: alpha);
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(turn);
        // Tumbling: the piece narrows as it turns edge on.
        canvas.scale(math.cos(turn * 2).abs() * 0.8 + 0.2, 1);
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: s, height: s * 0.5),
          paint,
        );
        canvas.restore();
      }
    case EffectOverlay.lightLeak:
      for (final p in particles.take(math.max(1, (3 * k).ceil()))) {
        final c = Offset(
          (p.x + p.sway * math.sin(2 * math.pi * u + p.phase)) * size.width,
          (p.y + p.sway * math.cos(2 * math.pi * u + p.phase)) * size.height,
        );
        final r = p.size * math.max(size.width, size.height);
        final color = _leakColors[p.hue % _leakColors.length];
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = Gradient.radial(c, r, [
              color.withValues(alpha: 0.45 * alpha),
              color.withValues(alpha: 0),
            ]),
        );
      }
  }
}

double _fract(double v) => v - v.floorToDouble();

Path _heart(double s) => Path()
  ..moveTo(0, s * 0.35)
  ..cubicTo(-s * 0.9, -s * 0.2, -s * 0.35, -s * 0.85, 0, -s * 0.3)
  ..cubicTo(s * 0.35, -s * 0.85, s * 0.9, -s * 0.2, 0, s * 0.35)
  ..close();

const _heartColors = [
  Color(0xFFFF4D6D),
  Color(0xFFFF8FA3),
  Color(0xFFE5383B),
  Color(0xFFFFB3C1),
];

const _confettiColors = [
  Color(0xFFFF595E),
  Color(0xFFFFCA3A),
  Color(0xFF8AC926),
  Color(0xFF1982C4),
  Color(0xFF6A4C93),
  Color(0xFFFF924C),
];

const _leakColors = [Color(0xFFFF8C42), Color(0xFFFF3C78), Color(0xFFFFD166)];

class _Particle {
  const _Particle({
    required this.x,
    required this.y,
    required this.size,
    required this.cycles,
    required this.wave,
    required this.sway,
    required this.phase,
    required this.alpha,
    required this.hue,
  });

  /// Start, as shares of the frame.
  final double x, y;

  /// Radius or length, as a share of the frame.
  final double size;

  /// Whole trips across the frame per loop; whole, so the loop is seamless.
  final int cycles;

  /// Whole side to side swings per loop.
  final int wave;
  final double sway;
  final double phase;
  final double alpha;
  final int hue;
}

final _particles = <EffectOverlay, List<_Particle>>{};

/// Fixed particles for [overlay]: the same seed every run, so the preview
/// and every export draw the same ones.
List<_Particle> _make(EffectOverlay overlay) {
  final r = math.Random(overlay.index * 7919 + 17);
  double between(double a, double b) => a + (b - a) * r.nextDouble();
  int whole(int a, int b) => a + r.nextInt(b - a + 1);
  _Particle one({
    required double size,
    required int cycles,
    required int wave,
    required double sway,
    double alpha = 1,
    double? x,
    double? y,
  }) => _Particle(
    x: x ?? r.nextDouble(),
    y: y ?? r.nextDouble(),
    size: size,
    cycles: cycles,
    wave: wave,
    sway: sway,
    phase: between(0, 2 * math.pi),
    alpha: alpha,
    hue: r.nextInt(12),
  );

  return switch (overlay) {
    EffectOverlay.none => const [],
    EffectOverlay.snow => [
      for (var i = 0; i < 160; i++)
        one(
          size: between(0.002, 0.007),
          cycles: whole(1, 2),
          wave: whole(1, 2),
          sway: between(0.005, 0.03),
          alpha: between(0.5, 1),
        ),
    ],
    EffectOverlay.rain => [
      for (var i = 0; i < 140; i++)
        one(
          size: between(0.04, 0.09),
          cycles: whole(5, 8),
          wave: 0,
          sway: 0,
          alpha: between(0.4, 1),
        ),
    ],
    EffectOverlay.fireflies => [
      for (var i = 0; i < 28; i++)
        one(
          size: between(0.004, 0.008),
          cycles: whole(1, 2),
          wave: whole(1, 2),
          sway: between(0.03, 0.08),
          x: between(0.05, 0.95),
          y: between(0.2, 0.95),
        ),
    ],
    EffectOverlay.bubbles => [
      for (var i = 0; i < 30; i++)
        one(
          size: between(0.015, 0.045),
          cycles: 1,
          wave: whole(1, 2),
          sway: between(0.01, 0.03),
        ),
    ],
    EffectOverlay.hearts => [
      for (var i = 0; i < 26; i++)
        one(
          size: between(0.03, 0.06),
          cycles: 1,
          wave: whole(1, 2),
          sway: between(0.01, 0.04),
          alpha: between(0.7, 1),
        ),
    ],
    EffectOverlay.confetti => [
      for (var i = 0; i < 120; i++)
        one(
          size: between(0.012, 0.022),
          cycles: whole(1, 2),
          wave: whole(1, 3),
          sway: between(0.005, 0.02),
        ),
    ],
    EffectOverlay.lightLeak => [
      one(size: 0.55, cycles: 1, wave: 1, sway: 0.15, x: 0.1, y: 0.15),
      one(size: 0.45, cycles: 1, wave: 1, sway: 0.12, x: 0.9, y: 0.7),
      one(size: 0.4, cycles: 1, wave: 1, sway: 0.1, x: 0.5, y: 0.05),
    ],
  };
}
