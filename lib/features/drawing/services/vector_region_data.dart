import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import 'region_mask_data.dart';
import 'themed_page_load_log.dart';

/// One fillable region: closed polygon subpaths in mask/viewBox coordinates.
class VectorRegion {
  VectorRegion({
    required this.id,
    required this.path,
    required this.bounds,
  });

  final int id;
  final Path path;
  final Rect bounds;

  @visibleForTesting
  static VectorRegion fromSubpaths({
    required int id,
    required List<List<Offset>> subpaths,
    Rect? bounds,
  }) {
    final path = Path()..fillType = PathFillType.evenOdd;
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;

    for (final ring in subpaths) {
      if (ring.length < 3) continue;
      path.moveTo(ring[0].dx, ring[0].dy);
      for (var i = 1; i < ring.length; i++) {
        path.lineTo(ring[i].dx, ring[i].dy);
      }
      path.close();
      for (final p in ring) {
        minX = minX < p.dx ? minX : p.dx;
        minY = minY < p.dy ? minY : p.dy;
        maxX = maxX > p.dx ? maxX : p.dx;
        maxY = maxY > p.dy ? maxY : p.dy;
      }
    }

    return VectorRegion(
      id: id,
      path: path,
      bounds: bounds ??
          Rect.fromLTRB(minX, minY, maxX, maxY),
    );
  }
}

/// Spatial grid + [Path.contains] hit testing for vector bucket fill.
class VectorRegionData {
  VectorRegionData._({
    required this.width,
    required this.height,
    required this.regions,
    required this.regionsById,
    required this.gridCellSize,
    required Map<int, List<int>> grid,
  }) : _grid = grid;

  final int width;
  final int height;
  final List<VectorRegion> regions;
  final Map<int, VectorRegion> regionsById;
  final int gridCellSize;
  final Map<int, List<int>> _grid;

  static Future<VectorRegionData?> loadFromAsset(String assetPath) async {
    try {
      final sw = Stopwatch()..start();
      final raw = await rootBundle.loadString(assetPath);
      ThemedPageLoadLog.mark(
        'vector regions bundle load ${sw.elapsedMilliseconds}ms ($assetPath)',
      );

      final json = jsonDecode(raw) as Map<String, dynamic>;
      final w = (json['width'] as num).toInt();
      final h = (json['height'] as num).toInt();
      final cell = (json['grid_cell_size'] as num?)?.toInt() ?? 128;
      final list = json['regions'] as List<dynamic>;

      final regions = <VectorRegion>[];
      for (final entry in list) {
        final m = entry as Map<String, dynamic>;
        final id = (m['id'] as num).toInt();
        final bbox = m['bbox'] as List<dynamic>?;
        final subpathsRaw = m['subpaths'] as List<dynamic>;
        final subpaths = <List<Offset>>[];
        for (final sp in subpathsRaw) {
          final ring = <Offset>[];
          for (final pt in sp as List<dynamic>) {
            ring.add(Offset(
              (pt[0] as num).toDouble(),
              (pt[1] as num).toDouble(),
            ));
          }
          subpaths.add(ring);
        }
        Rect? bounds;
        if (bbox != null && bbox.length >= 4) {
          bounds = Rect.fromLTWH(
            (bbox[0] as num).toDouble(),
            (bbox[1] as num).toDouble(),
            (bbox[2] as num).toDouble(),
            (bbox[3] as num).toDouble(),
          );
        }
        regions.add(VectorRegion.fromSubpaths(
          id: id,
          subpaths: subpaths,
          bounds: bounds,
        ));
      }

      final byId = {for (final r in regions) r.id: r};
      final grid = _buildGrid(regions, w, h, cell);

      ThemedPageLoadLog.mark(
        'vector regions ready ${sw.elapsedMilliseconds}ms '
        '(${regions.length} regions, cell=$cell)',
      );

      return VectorRegionData._(
        width: w,
        height: h,
        regions: regions,
        regionsById: byId,
        gridCellSize: cell,
        grid: grid,
      );
    } catch (_) {
      ThemedPageLoadLog.mark('vector regions load failed ($assetPath)');
      return null;
    }
  }

  static Map<int, List<int>> _buildGrid(
    List<VectorRegion> regions,
    int w,
    int h,
    int cell,
  ) {
    final cols = (w / cell).ceil();
    final grid = <int, List<int>>{};
    for (final region in regions) {
      final b = region.bounds;
      final c0 = (b.left / cell).floor().clamp(0, cols - 1);
      final c1 = ((b.right - 1) / cell).floor().clamp(0, cols - 1);
      final r0 = (b.top / cell).floor().clamp(0, (h / cell).ceil() - 1);
      final r1 = ((b.bottom - 1) / cell).floor().clamp(0, (h / cell).ceil() - 1);
      for (var row = r0; row <= r1; row++) {
        for (var col = c0; col <= c1; col++) {
          final key = row * cols + col;
          grid.putIfAbsent(key, () => []).add(region.id);
        }
      }
    }
    return grid;
  }

  /// Mask-space point → region id, or null if outside all regions.
  int? hitTestMaskPoint(Offset maskPoint) {
    final x = maskPoint.dx;
    final y = maskPoint.dy;
    if (x < 0 || y < 0 || x >= width || y >= height) return null;

    final cols = (width / gridCellSize).ceil();
    final col = (x / gridCellSize).floor().clamp(0, cols - 1);
    final row = (y / gridCellSize).floor().clamp(0, (height / gridCellSize).ceil() - 1);
    final key = row * cols + col;
    final candidates = _grid[key];
    if (candidates == null || candidates.isEmpty) return null;

    // Prefer smaller regions when nested (e.g. eye inside head).
    final sorted = candidates
        .map((id) => regionsById[id]!)
        .toList()
      ..sort((a, b) {
        final areaA = a.bounds.width * a.bounds.height;
        final areaB = b.bounds.width * b.bounds.height;
        return areaA.compareTo(areaB);
      });

    for (final region in sorted) {
      if (region.path.contains(maskPoint)) return region.id;
    }
    return null;
  }

  /// Canvas tap → region id ([BoxFit.contain] mapping matches mask pipeline).
  /// When [snapRadiusMaskPx] > 0, searches nearby mask pixels if the tap misses.
  int? regionIdAtCanvasPoint(
    Offset canvasPoint,
    Size canvasSize, {
    int snapRadiusMaskPx = 0,
  }) {
    final mp = RegionMaskData.canvasPointToMaskPixel(
      canvasPoint: canvasPoint,
      canvasSize: canvasSize,
      maskWidth: width,
      maskHeight: height,
    );
    final direct = hitTestMaskPoint(mp);
    if (direct != null || snapRadiusMaskPx <= 0) return direct;
    return nearestFillableRegionId(mp.dx, mp.dy, snapRadiusMaskPx);
  }

  /// Nearest fillable region within [maxRadiusMaskPx] of mask pixel (x, y).
  int? nearestFillableRegionId(double x, double y, int maxRadiusMaskPx) {
    if (maxRadiusMaskPx <= 0) return null;
    final cx = x.round().clamp(0, width - 1);
    final cy = y.round().clamp(0, height - 1);
    for (var r = 1; r <= maxRadiusMaskPx; r++) {
      for (var dy = -r; dy <= r; dy++) {
        for (var dx = -r; dx <= r; dx++) {
          if (dx.abs() != r && dy.abs() != r) continue;
          final px = cx + dx;
          final py = cy + dy;
          if (px < 0 || py < 0 || px >= width || py >= height) continue;
          final id = hitTestMaskPoint(Offset(px.toDouble(), py.toDouble()));
          if (id != null) return id;
        }
      }
    }
    return null;
  }

  /// Fitted rect for [BoxFit.contain] (mask coords → canvas).
  static Rect fittedRect(Size canvasSize, int srcW, int srcH) {
    if (srcW <= 0 || srcH <= 0) {
      return Offset.zero & canvasSize;
    }
    final scale = canvasSize.width / srcW < canvasSize.height / srcH
        ? canvasSize.width / srcW
        : canvasSize.height / srcH;
    final fittedW = srcW * scale;
    final fittedH = srcH * scale;
    final left = (canvasSize.width - fittedW) * 0.5;
    final top = (canvasSize.height - fittedH) * 0.5;
    return Rect.fromLTWH(left, top, fittedW, fittedH);
  }

  /// Union of fillable regions in canvas space.
  Path buildCanvasClipPath(Size canvasSize) {
    final fitted = fittedRect(canvasSize, width, height);
    final sx = fitted.width / width;
    final sy = fitted.height / height;
    final combined = Path()..fillType = PathFillType.evenOdd;
    final m = Matrix4.identity()
      ..translateByDouble(fitted.left, fitted.top, 0, 1)
      ..scaleByDouble(sx, sy, 1, 1);
    for (final region in regions) {
      combined.addPath(region.path.transform(m.storage), Offset.zero);
    }
    return combined;
  }

  /// One fillable region in canvas space (vector bucket / hit tests).
  Path buildCanvasClipPathForRegion(Size canvasSize, int regionId) {
    final region = regionsById[regionId];
    if (region == null) return Path();
    final fitted = fittedRect(canvasSize, width, height);
    final sx = fitted.width / width;
    final sy = fitted.height / height;
    final m = Matrix4.identity()
      ..translateByDouble(fitted.left, fitted.top, 0, 1)
      ..scaleByDouble(sx, sy, 1, 1);
    return region.path.transform(m.storage);
  }

  /// Mask-space point inside [regionId] (ignores other regions).
  bool containsMaskPointInRegion(Offset maskPoint, int regionId) {
    final region = regionsById[regionId];
    if (region == null) return false;
    return region.path.contains(maskPoint);
  }

  /// True when [canvasPoint] lies inside [regionId].
  bool containsCanvasPointInRegion(
    Offset canvasPoint,
    Size canvasSize,
    int regionId,
  ) {
    final mp = RegionMaskData.canvasPointToMaskPixel(
      canvasPoint: canvasPoint,
      canvasSize: canvasSize,
      maskWidth: width,
      maskHeight: height,
    );
    return containsMaskPointInRegion(mp, regionId);
  }

  /// True when [canvasPoint] is inside a fillable region (not ink / outside art).
  bool containsFillableCanvasPoint(Offset canvasPoint, Size canvasSize) {
    return regionIdAtCanvasPoint(canvasPoint, canvasSize) != null;
  }
}
