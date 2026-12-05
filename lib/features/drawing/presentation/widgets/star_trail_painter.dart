import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Path distance to the end of the segment *before* the last point
/// (start of the segment (points[-2] → points[-1])).
double pathDistanceAtStartOfLastSegment(List<Offset> points) {
  if (points.length < 2) return 0;
  var d = 0.0;
  for (var i = 1; i < points.length - 1; i++) {
    d += (points[i] - points[i - 1]).distance;
  }
  return d;
}

/// Total length of the polyline in [points].
double totalPathDistance(List<Offset> points) {
  if (points.length < 2) return 0;
  var d = 0.0;
  for (var i = 1; i < points.length; i++) {
    d += (points[i] - points[i - 1]).distance;
  }
  return d;
}

/// Tunable star-trail behaviour (performance-oriented defaults).
class StarTrailConfig {
  const StarTrailConfig({
    this.maxParticles = 260,
    this.spawnEveryPx = 11.0,
    this.particlesPerSpawn = 1,
    this.burstCount = 14,
    this.minLifetime = 0.28,
    this.maxLifetime = 0.62,
    this.minSize = 1.6,
    this.maxSize = 4.2,
    this.glowScale = 1.45,
    this.drag = 0.965,
    this.gravity = 28.0,
  });

  final int maxParticles;
  final double spawnEveryPx;
  final int particlesPerSpawn;
  final int burstCount;
  final double minLifetime;
  final double maxLifetime;
  final double minSize;
  final double maxSize;
  /// Extra scale for soft under-layer (no blur — cheap glow).
  final double glowScale;
  final double drag;
  final double gravity;
}

/// Single star particle (mutable for zero-allocation tick loop).
class StarParticle {
  StarParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.rotation,
    required this.rotationSpeed,
    required this.size,
    this.age = 0,
    required this.lifetime,
    required this.color,
  });

  double x, y, vx, vy;
  double rotation, rotationSpeed;
  double size;
  double age;
  double lifetime;
  Color color;
}

/// [CustomPainter] that draws many rotated 5-point stars in one pass.
class StarTrailPainter extends CustomPainter {
  StarTrailPainter({
    required this.particles,
    required this.baseTint,
    this.config = const StarTrailConfig(),
    super.repaint,
  });

  final List<StarParticle> particles;
  final Color baseTint;
  final StarTrailConfig config;

  static final Path _unitStar = _buildUnitStarPath();

  /// Normalized star around (0,0), outer radius ≈ 1.
  static Path _buildUnitStarPath() {
    const spikes = 5;
    const outer = 1.0;
    const inner = 0.4;
    final path = Path();
    for (int i = 0; i < spikes * 2; i++) {
      final r = i.isEven ? outer : inner;
      final a = -math.pi / 2 + math.pi * i / spikes;
      final x = r * math.cos(a);
      final y = r * math.sin(a);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  static void tickParticles(List<StarParticle> list, double dt, StarTrailConfig cfg) {
    for (final p in list) {
      p.age += dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.rotation += p.rotationSpeed * dt;
      p.vy += cfg.gravity * dt;
      p.vx *= cfg.drag;
      p.vy *= cfg.drag;
    }
    list.removeWhere((p) => p.age >= p.lifetime);
  }

  static void trimToCap(List<StarParticle> list, int max) {
    final over = list.length - max;
    if (over > 0) {
      list.removeRange(0, over);
    }
  }

  static void spawnAt(
    List<StarParticle> list,
    Offset o,
    Color strokeColor,
    math.Random rng,
    StarTrailConfig cfg,
  ) {
    final ang = rng.nextDouble() * math.pi * 2;
    final speed = 18 + rng.nextDouble() * 55;
    final life = cfg.minLifetime +
        rng.nextDouble() * (cfg.maxLifetime - cfg.minLifetime);
    final sz = cfg.minSize +
        rng.nextDouble() * (cfg.maxSize - cfg.minSize);
    final c = Color.lerp(strokeColor, Colors.white, 0.22 + rng.nextDouble() * 0.18)!;
    list.add(
      StarParticle(
        x: o.dx + (rng.nextDouble() - 0.5) * 5,
        y: o.dy + (rng.nextDouble() - 0.5) * 5,
        vx: math.cos(ang) * speed * 0.35,
        vy: math.sin(ang) * speed * 0.35 - 10,
        rotation: rng.nextDouble() * math.pi * 2,
        rotationSpeed: (rng.nextDouble() - 0.5) * 7,
        size: sz,
        age: 0,
        lifetime: life,
        color: c,
      ),
    );
    trimToCap(list, cfg.maxParticles);
  }

  static void spawnAlongSegment(
    List<StarParticle> list,
    Offset from,
    Offset to,
    Color strokeColor,
    math.Random rng,
    StarTrailConfig cfg,
  ) {
    final dist = (to - from).distance;
    if (dist < 0.5) {
      for (var i = 0; i < cfg.particlesPerSpawn; i++) {
        spawnAt(list, to, strokeColor, rng, cfg);
      }
      return;
    }
    final steps = math.min(
      14,
      math.max(1, (dist / cfg.spawnEveryPx).ceil()),
    );
    for (var s = 1; s <= steps; s++) {
      final t = s / steps;
      final p = Offset.lerp(from, to, t)!;
      for (var k = 0; k < cfg.particlesPerSpawn; k++) {
        spawnAt(
          list,
          p + Offset((rng.nextDouble() - 0.5) * 7, (rng.nextDouble() - 0.5) * 7),
          strokeColor,
          rng,
          cfg,
        );
      }
    }
  }

  /// Like [spawnAlongSegment], but each sample uses [colorForDistance] at
  /// path distance (from stroke start) so stars match a hue sweep.
  static void spawnAlongSegmentDistanceColored(
    List<StarParticle> list,
    Offset from,
    Offset to,
    double pathDistanceAtFrom,
    Color Function(double distanceAlongStroke) colorForDistance,
    math.Random rng,
    StarTrailConfig cfg,
  ) {
    final dist = (to - from).distance;
    if (dist < 0.5) {
      for (var i = 0; i < cfg.particlesPerSpawn; i++) {
        final c = colorForDistance(pathDistanceAtFrom + dist * 0.5);
        spawnAt(list, to, c, rng, cfg);
      }
      return;
    }
    final steps = math.min(
      14,
      math.max(1, (dist / cfg.spawnEveryPx).ceil()),
    );
    for (var s = 1; s <= steps; s++) {
      final t = s / steps;
      final p = Offset.lerp(from, to, t)!;
      final d  = pathDistanceAtFrom + t * dist;
      final c  = colorForDistance(d);
      for (var k = 0; k < cfg.particlesPerSpawn; k++) {
        spawnAt(
          list,
          p + Offset((rng.nextDouble() - 0.5) * 7, (rng.nextDouble() - 0.5) * 7),
          c,
          rng,
          cfg,
        );
      }
    }
  }

  static void burst(
    List<StarParticle> list,
    Offset center,
    Color strokeColor,
    math.Random rng,
    StarTrailConfig cfg,
  ) {
    for (var i = 0; i < cfg.burstCount; i++) {
      spawnAt(
        list,
        center + Offset((rng.nextDouble() - 0.5) * 14, (rng.nextDouble() - 0.5) * 14),
        strokeColor,
        rng,
        cfg,
      );
    }
  }

  /// [burst] with per-particle colour from a path-based spectrum (e.g. rainbow).
  static void burstDistanceColored(
    List<StarParticle> list,
    Offset center,
    double endPathDistance,
    Color Function(double distanceAlongStroke) colorForDistance,
    math.Random rng,
    StarTrailConfig cfg,
  ) {
    for (var i = 0; i < cfg.burstCount; i++) {
      // Offset along the stroke so each spark can land on a different hue.
      final spread = (i - cfg.burstCount * 0.5) * 3.4;
      final wobble = (rng.nextDouble() - 0.5) * 22.0;
      final d  = endPathDistance + spread + wobble;
      final c  = colorForDistance(d);
      spawnAt(
        list,
        center + Offset((rng.nextDouble() - 0.5) * 14, (rng.nextDouble() - 0.5) * 14),
        c,
        rng,
        cfg,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (particles.isEmpty) return;

    for (final p in particles) {
      if (p.age >= p.lifetime) continue;
      final lifeT = (p.age / p.lifetime).clamp(0.0, 1.0);
      final fadeIn = lifeT < 0.08 ? lifeT / 0.08 : 1.0;
      final fadeOut = 1.0 - lifeT;
      final op = (fadeIn * fadeOut * fadeOut).clamp(0.0, 1.0);
      if (op < 0.02) continue;

      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.rotate(p.rotation);

      final glowPaint = Paint()
        ..isAntiAlias = true
        ..color = Color.lerp(Colors.white, p.color, 0.15)!
            .withValues(alpha: op * 0.32)
        ..style = PaintingStyle.fill;

      canvas.scale(p.size * config.glowScale);
      canvas.drawPath(_unitStar, glowPaint);
      canvas.scale(1 / config.glowScale);

      final corePaint = Paint()
        ..isAntiAlias = true
        ..color = Color.lerp(baseTint, p.color, 0.55)!.withValues(alpha: op * 0.92)
        ..style = PaintingStyle.fill;

      canvas.scale(p.size);
      canvas.drawPath(_unitStar, corePaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant StarTrailPainter oldDelegate) => true;
}
