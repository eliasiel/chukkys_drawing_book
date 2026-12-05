import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'crayon_preset.dart';

/// Placed simple shape (from the shape popup), drawn as an outline; interior can
/// be [Tool.fill]’d like other regions.
enum SimpleShape {
  circle,
  square,
  triangle,
  diamond,
  hexagon,
  star,
  heart,
  pentagon,
  /// Axis-aligned ellipse in the placement rect.
  oval,
  /// Points right; fits [shapeRect].
  arrow,
  /// Plus / cross, union of two rounded bars.
  plus,
  moon,
  cloud,
  sun,
  house,
  tree,
  flower,
  car,
  boat,
  airplane,
  /// Overlapping triangular peaks.
  mountain,
  /// Smooth closed “S” band (fillable river).
  river,
  leaf,
  rock,
  /// Single letter A–Z or digit 0–9 ([Stroke.shapeGlyph]).
  glyph,
}

/// A single user-drawn stroke: an ordered list of canvas-space points plus
/// rendering metadata (color, width, special modes).
class Stroke {
  final List<Offset> points = [];
  final Color color;
  final double width;
  final bool isEraser;
  final bool isGlow;

  /// Non-null when the rainbow brush is active; supplies the shader gradient.
  /// Used as a fallback if [patternImage] is null.
  final Gradient? pattern;

  /// When set, the stroke is painted with this tiling image texture.
  /// Takes priority over [pattern]. Set after construction by DrawingCanvas.
  ui.Image? patternImage;

  /// Closed shape outline when non-null. Prefer [shapeRect] for new strokes;
  /// if null, legacy: one point in [points] and filled disk/square.
  final SimpleShape? simpleShape;
  /// Set with [SimpleShape.glyph]: one character `A`–`Z` or `0`–`9`.
  final String? shapeGlyph;
  final Rect? shapeRect;

  /// Stamp images drawn at [points] when [stampImage] is set; otherwise line mode.
  final bool isStampStroke;
  ui.Image? stampImage;

  /// Full-spectrum line: hue is derived from distance along the polyline.
  final bool isRainbowTrail;

  /// Scattered “airbrush” splats along the polyline ([Tool.spray], free canvas).
  final bool isSprayTrail;

  /// Waxy, grainy line ([Tool.crayon], free canvas).
  final bool isCrayon;

  /// When [isCrayon], which wax profile to use; null → [CrayonPreset.soft].
  final CrayonPreset? crayonPreset;

  /// Bucket fill inside a drag-placed outline ([shapeRect] non-null); vector path.
  Color? interiorFillColor;

  Stroke({
    required this.color,
    required this.width,
    this.isEraser = false,
    this.isGlow = false,
    this.pattern,
    this.patternImage,
    this.simpleShape,
    this.shapeGlyph,
    this.shapeRect,
    this.isStampStroke = false,
    this.stampImage,
    this.isRainbowTrail = false,
    this.isSprayTrail = false,
    this.isCrayon = false,
    this.crayonPreset,
    this.interiorFillColor,
  });
}
