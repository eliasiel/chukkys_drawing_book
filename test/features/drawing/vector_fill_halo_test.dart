import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chukkys_drawing_book/core/constants/asset_paths.dart';
import 'package:chukkys_drawing_book/core/constants/ui_config.dart';
import 'package:chukkys_drawing_book/features/drawing/services/vector_region_data.dart';
import 'package:chukkys_drawing_book/features/drawing/services/vector_region_fill_paint.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _turtleSvg =
    'assets/images/Animals/1-coloring-page-of-a-small-turtle-walking-slowly--.svg';

Future<Uint8List> _renderRegionFill({
  required VectorRegionData data,
  required int regionId,
  required bool useStrokeExpand,
  double expandPx = UIConfig.vectorRegionFillExpandPx,
}) async {
  const canvasSize = Size(512, 512);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Offset.zero & canvasSize,
    Paint()..color = const Color(0xFFFFFFFF),
  );

  final fitted = VectorRegionData.fittedRect(
    canvasSize,
    data.width,
    data.height,
  );
  final sx = fitted.width / data.width;
  final sy = fitted.height / data.height;

  canvas.save();
  canvas.translate(fitted.left, fitted.top);
  canvas.scale(sx, sy);

  final region = data.regionsById[regionId]!;
  const fillColor = Color(0xFFFF0000);
  if (useStrokeExpand) {
    VectorRegionFillPaint.paintExpandedPath(
      canvas,
      region.path,
      fillColor,
      expandPx: expandPx,
    );
  } else if (expandPx > 0) {
    final expanded = VectorRegionFillPaint.expandPathCentroid(region.path, expandPx);
    canvas.drawPath(
      expanded,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );
  } else {
    canvas.drawPath(
      region.path,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );
  }
  canvas.restore();

  final image = await recorder.endRecording().toImage(512, 512);
  final bd = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  expect(bd, isNotNull);
  return bd!.buffer.asUint8List();
}

Color _pixelRgba(Uint8List px, int width, int x, int y) {
  final i = (y * width + x) * 4;
  return Color.fromARGB(px[i + 3], px[i], px[i + 1], px[i + 2]);
}

Offset _maskToCanvas(Offset maskPoint, Size canvasSize, VectorRegionData data) {
  final fitted = VectorRegionData.fittedRect(
    canvasSize,
    data.width,
    data.height,
  );
  final sx = fitted.width / data.width;
  final sy = fitted.height / data.height;
  return Offset(
    fitted.left + maskPoint.dx * sx,
    fitted.top + maskPoint.dy * sy,
  );
}

int _countRedProbes(Uint8List px, List<Offset> probes, VectorRegionData data) {
  const canvasSize = Size(512, 512);
  var n = 0;
  for (final maskProbe in probes) {
    final c = _maskToCanvas(maskProbe, canvasSize, data);
    final x = c.dx.round().clamp(0, 511);
    final y = c.dy.round().clamp(0, 511);
    if (_pixelRgba(px, 512, x, y).r > 0.5) n++;
  }
  return n;
}

List<Offset> _probesNearShell(VectorRegionData data, int shellId) {
  final center = Offset(data.width / 2, data.height * 0.55);
  final out = <Offset>[];
  for (var d = 80.0; d < 220; d += 20) {
    for (var a = 0.0; a < 2 * math.pi; a += math.pi / 8) {
      final p = Offset(
        center.dx + math.cos(a) * d,
        center.dy + math.sin(a) * d,
      );
      if (data.hitTestMaskPoint(p) == shellId) out.add(p);
    }
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Vector fill halo (turtle pilot)', () {
    late VectorRegionData data;
    late int shellId;
    late List<Offset> shellProbes;

    setUpAll(() async {
      data = (await VectorRegionData.loadFromAsset(
        AssetPaths.vectorRegionsPathForSvg(_turtleSvg),
      ))!;
      final shellProbe = Offset(data.width / 2, data.height * 0.55);
      shellId = data.hitTestMaskPoint(shellProbe)!;
      shellProbes = _probesNearShell(data, shellId);
    });

    test('turtle shell region loads', () {
      expect(shellId, greaterThan(0));
      expect(shellProbes.length, greaterThanOrEqualTo(4));
    });

    test('stroke+nudge expand covers at least as much as bare fill', () async {
      final expandedPx = await _renderRegionFill(
        data: data,
        regionId: shellId,
        useStrokeExpand: true,
      );
      final barePx = await _renderRegionFill(
        data: data,
        regionId: shellId,
        useStrokeExpand: false,
        expandPx: 0,
      );

      expect(
        _countRedProbes(expandedPx, shellProbes, data),
        greaterThanOrEqualTo(_countRedProbes(barePx, shellProbes, data)),
      );
    });

    test('stroke expand beats centroid expand on shell probes', () async {
      final strokePx = await _renderRegionFill(
        data: data,
        regionId: shellId,
        useStrokeExpand: true,
      );
      final centroidPx = await _renderRegionFill(
        data: data,
        regionId: shellId,
        useStrokeExpand: false,
      );

      expect(
        _countRedProbes(strokePx, shellProbes, data),
        greaterThanOrEqualTo(_countRedProbes(centroidPx, shellProbes, data)),
      );
    });

    test('region fill paints turtle shell on canvas', () async {
      final px = await _renderRegionFill(
        data: data,
        regionId: shellId,
        useStrokeExpand: true,
      );

      expect(
        _countRedProbes(px, shellProbes, data),
        greaterThanOrEqualTo(3),
      );
    });
  });

  group('VectorRegionFillPaint unit', () {
    test('stroke expand fills outside a square boundary', () async {
      const size = 64.0;
      const expand = 8.0;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, size, size),
        Paint()..color = const Color(0xFFFFFFFF),
      );

      final path = Path()..addRect(const Rect.fromLTWH(16, 16, 32, 32));
      VectorRegionFillPaint.paintExpandedPath(
        canvas,
        path,
        const Color(0xFFFF0000),
        expandPx: expand,
      );

      final image = await recorder.endRecording().toImage(64, 64);
      final bd = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      final px = bd!.buffer.asUint8List();

      expect(_pixelRgba(px, 64, 14, 30).r, greaterThan(0.5));
    });
  });
}
