import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'stroke.dart' show SimpleShape;

/// Outline paths for [SimpleShape], fit to [rect] (stroke is drawn on the path).
abstract final class ShapePaths {
  static const List<SimpleShape> pickerOrder = [
    SimpleShape.circle,
    SimpleShape.square,
    SimpleShape.triangle,
    SimpleShape.diamond,
    SimpleShape.hexagon,
    SimpleShape.star,
    SimpleShape.heart,
    SimpleShape.pentagon,
    SimpleShape.oval,
    SimpleShape.arrow,
    SimpleShape.plus,
    SimpleShape.moon,
    SimpleShape.cloud,
    SimpleShape.sun,
    SimpleShape.house,
    SimpleShape.tree,
    SimpleShape.flower,
    SimpleShape.car,
    SimpleShape.boat,
    SimpleShape.airplane,
    SimpleShape.mountain,
    SimpleShape.river,
    SimpleShape.leaf,
    SimpleShape.rock,
  ];

  static Path pathInRect(SimpleShape kind, Rect r) {
    switch (kind) {
      case SimpleShape.circle:
        final s = r.shortestSide;
        return Path()
          ..addOval(Rect.fromCenter(center: r.center, width: s, height: s));
      case SimpleShape.square:
        final rr = RRect.fromRectAndRadius(
          r,
          Radius.circular(r.shortestSide * 0.08),
        );
        return Path()..addRRect(rr);
      case SimpleShape.triangle:
        return _triangle(r);
      case SimpleShape.diamond:
        return _diamond(r);
      case SimpleShape.hexagon:
        return _hexagon(r);
      case SimpleShape.star:
        return _star5(r);
      case SimpleShape.heart:
        return _heart(r);
      case SimpleShape.pentagon:
        return _pentagon(r);
      case SimpleShape.oval:
        return Path()..addOval(r);
      case SimpleShape.arrow:
        return _arrowRight(r);
      case SimpleShape.plus:
        return _plus(r);
      case SimpleShape.moon:
        return _moon(r);
      case SimpleShape.cloud:
        return _cloud(r);
      case SimpleShape.sun:
        return _sun(r);
      case SimpleShape.house:
        return _house(r);
      case SimpleShape.tree:
        return _tree(r);
      case SimpleShape.flower:
        return _flower(r);
      case SimpleShape.car:
        return _car(r);
      case SimpleShape.boat:
        return _boat(r);
      case SimpleShape.airplane:
        return _airplane(r);
      case SimpleShape.mountain:
        return _mountain(r);
      case SimpleShape.river:
        return _river(r);
      case SimpleShape.leaf:
        return _leaf(r);
      case SimpleShape.rock:
        return _rock(r);
      case SimpleShape.glyph:
        // Outline is drawn via [GlyphShapePainting]; rect kept for bounds checks.
        return Path()..addRect(r);
    }
  }

  /// Flat-bottom regular pentagon inscribed in [r].
  static Path _pentagon(Rect r) {
    final cx = r.center.dx;
    final cy = r.center.dy;
    final rx = r.width / 2;
    final ry = r.height / 2;
    final p = Path();
    for (var i = 0; i < 5; i++) {
      final a = math.pi / 2 + i * 2 * math.pi / 5;
      final x = cx + rx * math.cos(a);
      final y = cy - ry * math.sin(a);
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    p.close();
    return p;
  }

  /// Chunky arrow pointing right.
  static Path _arrowRight(Rect r) {
    final w = r.width;
    final h = r.height;
    final tip = 0.42 * w;
    final bodyH = h * 0.42;
    final y0 = r.center.dy - bodyH / 2;
    final y1 = r.center.dy + bodyH / 2;
    return Path()
      ..moveTo(r.left, y0)
      ..lineTo(r.right - tip, y0)
      ..lineTo(r.right - tip, r.top)
      ..lineTo(r.right, r.center.dy)
      ..lineTo(r.right - tip, r.bottom)
      ..lineTo(r.right - tip, y1)
      ..lineTo(r.left, y1)
      ..close();
  }

  /// Rounded “plus” (two bars).
  static Path _plus(Rect r) {
    final vw = r.width * 0.32;
    final vh = r.height;
    final hw = r.width;
    final hh = r.height * 0.32;
    final rc = Radius.circular(math.min(vw, hh) * 0.22);
    final vRect = Rect.fromCenter(center: r.center, width: vw, height: vh);
    final hRect = Rect.fromCenter(center: r.center, width: hw, height: hh);
    final pv = Path()..addRRect(RRect.fromRectAndRadius(vRect, rc));
    final ph = Path()..addRRect(RRect.fromRectAndRadius(hRect, rc));
    return Path.combine(PathOperation.union, pv, ph);
  }

  /// Point-up triangle with sharp corners (flat base).
  static Path _triangle(Rect r) {
    return Path()
      ..moveTo(r.center.dx, r.top)
      ..lineTo(r.right, r.bottom)
      ..lineTo(r.left, r.bottom)
      ..close();
  }

  static Path _diamond(Rect r) {
    final p = Path()
      ..moveTo(r.center.dx, r.top)
      ..lineTo(r.right, r.center.dy)
      ..lineTo(r.center.dx, r.bottom)
      ..lineTo(r.left, r.center.dy)
      ..close();
    return p;
  }

  /// Flat-top regular hexagon inscribed in [r].
  static Path _hexagon(Rect r) {
    final cx = r.center.dx;
    final cy = r.center.dy;
    final rx = r.width / 2;
    final ry = r.height / 2;
    final p = Path();
    for (var i = 0; i < 6; i++) {
      final a = -math.pi / 2 + i * math.pi / 3;
      final x = cx + rx * math.cos(a);
      final y = cy + ry * math.sin(a);
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    p.close();
    return p;
  }

  /// Five-point star; inner radius raised for softer, less spiky points.
  static Path _star5(Rect r) {
    final cx = r.center.dx;
    final cy = r.center.dy;
    final ro = math.min(r.width, r.height) / 2;
    final ri = ro * 0.52;
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rad = i.isEven ? ro : ri;
      final x = cx + rad * math.cos(a);
      final y = cy + rad * math.sin(a);
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    p.close();
    return p;
  }

  /// Heart outline (24×24 Material-style path, scaled to [r]).
  static Path _heart(Rect r) {
    double sx(double x) => r.left + (x / 24) * r.width;
    double sy(double y) => r.top + (y / 24) * r.height;
    return Path()
      ..moveTo(sx(12), sy(21.35))
      ..cubicTo(sx(7.55), sy(16.6), sx(3), sy(12.57), sx(3), sy(8.5))
      ..cubicTo(sx(3), sy(5.41), sx(5.11), sy(3), sx(7.5), sy(3))
      ..cubicTo(sx(9.41), sy(3), sx(11), sy(4.22), sx(12), sy(5.47))
      ..cubicTo(sx(13), sy(4.22), sx(14.59), sy(3), sx(16.5), sy(3))
      ..cubicTo(sx(18.89), sy(3), sx(21), sy(5.41), sx(21), sy(8.5))
      ..cubicTo(sx(21), sy(12.57), sx(16.45), sy(16.61), sx(12), sy(21.35))
      ..close();
  }

  static Path _moon(Rect r) {
    final big = Path()..addOval(r);
    final bite = Path()
      ..addOval(
        Rect.fromCenter(
          center: r.center + Offset(r.width * 0.24, -r.height * 0.06),
          width: r.width * 0.74,
          height: r.height * 0.74,
        ),
      );
    return Path.combine(PathOperation.difference, big, bite);
  }

  static Path _cloud(Rect r) {
    final cx = r.center.dx;
    final cy = r.center.dy;
    final w = r.width;
    final h = r.height;
    Path blob(Offset c, double rad) =>
        Path()..addOval(Rect.fromCircle(center: c, radius: rad));
    var u = blob(Offset(cx - w * 0.28, cy + h * 0.1), w * 0.22);
    u = Path.combine(PathOperation.union, u, blob(Offset(cx, cy - h * 0.1), w * 0.26));
    u = Path.combine(PathOperation.union, u, blob(Offset(cx + w * 0.28, cy + h * 0.1), w * 0.22));
    u = Path.combine(PathOperation.union, u, blob(Offset(cx - w * 0.06, cy + h * 0.2), w * 0.2));
    u = Path.combine(PathOperation.union, u, blob(Offset(cx + w * 0.14, cy + h * 0.2), w * 0.2));
    return u;
  }

  static Path _sun(Rect r) {
    final cx = r.center.dx;
    final cy = r.center.dy;
    final ro = math.min(r.width, r.height) * 0.22;
    var p = Path()..addOval(Rect.fromCircle(center: r.center, radius: ro));
    const n = 10;
    final outerR = math.min(r.width, r.height) * 0.48;
    for (var i = 0; i < n; i++) {
      final a1 = -math.pi / 2 + i * 2 * math.pi / n;
      final a2 = a1 + 2 * math.pi / n;
      final amid = (a1 + a2) / 2;
      final tri = Path()
        ..moveTo(cx + ro * 0.85 * math.cos(a1), cy + ro * 0.85 * math.sin(a1))
        ..lineTo(cx + outerR * math.cos(amid), cy + outerR * math.sin(amid))
        ..lineTo(cx + ro * 0.85 * math.cos(a2), cy + ro * 0.85 * math.sin(a2))
        ..close();
      p = Path.combine(PathOperation.union, p, tri);
    }
    return p;
  }

  static Path _house(Rect r) {
    final roofH = r.height * 0.38;
    final bodyTop = r.top + roofH;
    return Path()
      ..moveTo(r.left, r.bottom)
      ..lineTo(r.left, bodyTop)
      ..lineTo(r.center.dx, r.top)
      ..lineTo(r.right, bodyTop)
      ..lineTo(r.right, r.bottom)
      ..close();
  }

  static Path _tree(Rect r) {
    final trunkW = r.width * 0.2;
    final trunkH = r.height * 0.28;
    final trunkLeft = r.center.dx - trunkW / 2;
    final trunkTop = r.bottom - trunkH;
    final trunk = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(trunkLeft, trunkTop, trunkW, trunkH),
          Radius.circular(trunkW * 0.22),
        ),
      );
    final foliageR = Rect.fromLTWH(
      r.left,
      r.top,
      r.width,
      r.height - trunkH * 0.82,
    );
    final foliage = _triangle(foliageR);
    return Path.combine(PathOperation.union, trunk, foliage);
  }

  static Path _flower(Rect r) {
    final c = r.center;
    final pr = r.shortestSide * 0.11;
    var p = Path()..addOval(Rect.fromCircle(center: c, radius: pr));
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * math.pi / 5 - math.pi / 2;
      final ox = c.dx + math.cos(a) * r.width * 0.28;
      final oy = c.dy + math.sin(a) * r.height * 0.28;
      final petal = Path()
        ..addOval(
          Rect.fromCenter(
            center: Offset(ox, oy),
            width: r.width * 0.36,
            height: r.height * 0.2,
          ),
        );
      p = Path.combine(PathOperation.union, p, petal);
    }
    return p;
  }

  static Path _car(Rect r) {
    final body = Path()
      ..moveTo(r.left + r.width * 0.06, r.bottom - r.height * 0.26)
      ..lineTo(r.left + r.width * 0.1, r.top + r.height * 0.44)
      ..quadraticBezierTo(
        r.left + r.width * 0.22,
        r.top + r.height * 0.32,
        r.center.dx - r.width * 0.02,
        r.top + r.height * 0.34,
      )
      ..lineTo(r.center.dx + r.width * 0.32, r.top + r.height * 0.34)
      ..quadraticBezierTo(
        r.right - r.width * 0.12,
        r.top + r.height * 0.32,
        r.right - r.width * 0.08,
        r.bottom - r.height * 0.26,
      )
      ..lineTo(r.left + r.width * 0.06, r.bottom - r.height * 0.26)
      ..close();
    final w1 = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(r.left + r.width * 0.28, r.bottom - r.height * 0.12),
          radius: r.height * 0.13,
        ),
      );
    final w2 = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(r.right - r.width * 0.28, r.bottom - r.height * 0.12),
          radius: r.height * 0.13,
        ),
      );
    var u = Path.combine(PathOperation.union, body, w1);
    return Path.combine(PathOperation.union, u, w2);
  }

  static Path _boat(Rect r) {
    final hull = Path()
      ..moveTo(r.left + r.width * 0.06, r.bottom - r.height * 0.22)
      ..quadraticBezierTo(
        r.center.dx,
        r.bottom - r.height * 0.06,
        r.right - r.width * 0.06,
        r.bottom - r.height * 0.22,
      )
      ..lineTo(r.right - r.width * 0.12, r.top + r.height * 0.52)
      ..lineTo(r.left + r.width * 0.12, r.top + r.height * 0.52)
      ..close();
    final sail = Path()
      ..moveTo(r.center.dx, r.top + r.height * 0.08)
      ..lineTo(r.center.dx, r.top + r.height * 0.52)
      ..lineTo(r.center.dx + r.width * 0.2, r.top + r.height * 0.38)
      ..close();
    return Path.combine(PathOperation.union, hull, sail);
  }

  static Path _airplane(Rect r) {
    return Path()
      ..moveTo(r.left + r.width * 0.04, r.center.dy)
      ..lineTo(r.left + r.width * 0.42, r.center.dy - r.height * 0.14)
      ..lineTo(r.left + r.width * 0.52, r.top + r.height * 0.12)
      ..lineTo(r.right - r.width * 0.06, r.center.dy)
      ..lineTo(r.left + r.width * 0.52, r.bottom - r.height * 0.12)
      ..lineTo(r.left + r.width * 0.42, r.center.dy + r.height * 0.14)
      ..close();
  }

  static Path _mountain(Rect r) {
    final p1 = Path()
      ..moveTo(r.left + r.width * 0.06, r.bottom)
      ..lineTo(r.left + r.width * 0.32, r.top + r.height * 0.26)
      ..lineTo(r.left + r.width * 0.5, r.bottom)
      ..close();
    final p2 = Path()
      ..moveTo(r.left + r.width * 0.26, r.bottom)
      ..lineTo(r.center.dx, r.top + r.height * 0.06)
      ..lineTo(r.left + r.width * 0.74, r.bottom)
      ..close();
    final p3 = Path()
      ..moveTo(r.left + r.width * 0.48, r.bottom)
      ..lineTo(r.right - r.width * 0.16, r.top + r.height * 0.32)
      ..lineTo(r.right - r.width * 0.04, r.bottom)
      ..close();
    var u = Path.combine(PathOperation.union, p1, p2);
    return Path.combine(PathOperation.union, u, p3);
  }

  static Path _river(Rect r) {
    return Path()
      ..moveTo(r.left + r.width * 0.08, r.top + r.height * 0.22)
      ..cubicTo(
        r.left + r.width * 0.38,
        r.top + r.height * 0.04,
        r.left + r.width * 0.62,
        r.top + r.height * 0.52,
        r.right - r.width * 0.1,
        r.top + r.height * 0.38,
      )
      ..lineTo(r.right - r.width * 0.05, r.bottom - r.height * 0.1)
      ..cubicTo(
        r.left + r.width * 0.52,
        r.bottom - r.height * 0.02,
        r.left + r.width * 0.18,
        r.top + r.height * 0.48,
        r.left + r.width * 0.08,
        r.top + r.height * 0.32,
      )
      ..close();
  }

  static Path _leaf(Rect r) {
    final cx = r.center.dx;
    return Path()
      ..moveTo(cx, r.top + r.height * 0.08)
      ..cubicTo(
        r.right - r.width * 0.02,
        r.top + r.height * 0.34,
        r.right - r.width * 0.06,
        r.bottom - r.height * 0.14,
        cx,
        r.bottom - r.height * 0.06,
      )
      ..cubicTo(
        r.left + r.width * 0.06,
        r.bottom - r.height * 0.14,
        r.left + r.width * 0.02,
        r.top + r.height * 0.34,
        cx,
        r.top + r.height * 0.08,
      )
      ..close();
  }

  static Path _rock(Rect r) {
    return Path()
      ..moveTo(r.left + r.width * 0.14, r.bottom - r.height * 0.08)
      ..lineTo(r.left + r.width * 0.04, r.top + r.height * 0.52)
      ..quadraticBezierTo(
        r.left + r.width * 0.1,
        r.top + r.height * 0.18,
        r.center.dx - r.width * 0.06,
        r.top + r.height * 0.12,
      )
      ..quadraticBezierTo(
        r.center.dx + r.width * 0.18,
        r.top + r.height * 0.06,
        r.right - r.width * 0.08,
        r.top + r.height * 0.32,
      )
      ..lineTo(r.right - r.width * 0.04, r.bottom - r.height * 0.2)
      ..quadraticBezierTo(
        r.right - r.width * 0.22,
        r.bottom - r.height * 0.02,
        r.left + r.width * 0.14,
        r.bottom - r.height * 0.08,
      )
      ..close();
  }
}

