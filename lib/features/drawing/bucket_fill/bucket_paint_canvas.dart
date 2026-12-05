import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/flood_fill_engine.dart';
import 'bucket_fill_pipeline.dart';

/// Interactive canvas: rasterized SVG line art + tap-to-fill bucket regions.
///
/// Pipeline: the [svgData] is kept as vector on disk and rasterized in memory
/// once per layout size (device resolution × DPR) so lines stay sharp. Taps are
/// mapped from widget space into image space (accounting for the [BoxFit.contain]
/// letterbox) and a tolerant, queue-based flood fill runs off the UI thread.
class BucketPaintCanvas extends StatefulWidget {
  const BucketPaintCanvas({
    super.key,
    required this.svgData,
    this.fillColor = Colors.red,
    this.connectivity = FloodFillConnectivity.four,
    this.useIsolate = true,
    this.onFilled,
  });

  /// Raw SVG markup (kept as vector; rasterized in memory on load).
  final String svgData;

  /// Color applied on each bucket tap.
  final Color fillColor;

  /// 4-way (standard bucket) or 8-way (fills through diagonal pixel corners).
  final FloodFillConnectivity connectivity;

  /// Offload pixel work to a worker [Isolate] above a size threshold. Disable
  /// only in widget tests, where `pumpAndSettle` cannot await isolate futures.
  final bool useIsolate;

  /// Called after a successful fill with the image-space point and pixel count.
  final void Function(Offset imagePoint, int filledPixels)? onFilled;

  @override
  State<BucketPaintCanvas> createState() => BucketPaintCanvasState();
}

class BucketPaintCanvasState extends State<BucketPaintCanvas> {
  ui.Image? _barrier;
  ui.Image? _fillLayer;
  bool _loading = true;
  bool _filling = false;
  Size? _lastLayoutSize;
  double _pixelRatio = 1.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pixelRatio = MediaQuery.devicePixelRatioOf(context);
  }

  @override
  void dispose() {
    _barrier?.dispose();
    _fillLayer?.dispose();
    super.dispose();
  }

  /// Resets every filled region back to blank paper (keeps the barrier).
  Future<void> clear() async {
    final barrier = _barrier;
    if (barrier == null || _filling) return;
    final paper = await BucketFillPipeline.blankPaper(
      barrier.width,
      barrier.height,
    );
    if (!mounted) {
      paper.dispose();
      return;
    }
    _fillLayer?.dispose();
    setState(() => _fillLayer = paper);
  }

  Future<void> _ensureRasterized(Size layoutSize) async {
    if (layoutSize.width < 1 || layoutSize.height < 1) return;
    if (_lastLayoutSize == layoutSize && _barrier != null) return;

    _lastLayoutSize = layoutSize;
    if (!_loading) setState(() => _loading = true);

    final w = (layoutSize.width * _pixelRatio).round().clamp(1, 8192);
    final h = (layoutSize.height * _pixelRatio).round().clamp(1, 8192);

    final barrier = await BucketFillPipeline.rasterizeSvg(
      svgData: widget.svgData,
      width: w,
      height: h,
    );
    if (!mounted) {
      barrier?.dispose();
      return;
    }
    if (barrier == null) {
      // Rasterization failed — stop the spinner so taps are not swallowed.
      setState(() => _loading = false);
      return;
    }

    final paper = await BucketFillPipeline.blankPaper(w, h);
    if (!mounted) {
      barrier.dispose();
      paper.dispose();
      return;
    }

    _barrier?.dispose();
    _fillLayer?.dispose();
    setState(() {
      _barrier = barrier;
      _fillLayer = paper;
      _loading = false;
    });
  }

  Future<void> _handleTap(Offset local, Size layoutSize) async {
    if (_loading || _filling || _barrier == null || _fillLayer == null) return;

    final imagePoint = mapTapToImage(
      local: local,
      layoutSize: layoutSize,
      imageWidth: _barrier!.width,
      imageHeight: _barrier!.height,
    );
    if (imagePoint == null) return;

    setState(() => _filling = true);
    try {
      final result = await BucketFillPipeline.fillAt(
        barrierImage: _barrier!,
        fillLayer: _fillLayer!,
        tapPoint: imagePoint,
        fillColor: widget.fillColor,
        connectivity: widget.connectivity,
        useIsolate: widget.useIsolate,
      );
      if (!mounted || result == null) return;

      _fillLayer?.dispose();
      setState(() => _fillLayer = result.image);
      widget.onFilled?.call(
        imagePoint,
        result.metrics?.filledPixelCount ?? 0,
      );
    } finally {
      if (mounted) setState(() => _filling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        if (size.width > 0 && size.height > 0 && _lastLayoutSize != size) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _ensureRasterized(size);
          });
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _handleTap(details.localPosition, size),
          child: CustomPaint(
            painter: _BucketPaintPainter(
              fillLayer: _fillLayer,
              barrier: _barrier,
            ),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : const SizedBox.expand(),
          ),
        );
      },
    );
  }
}

/// Maps a tap in widget space to image-space pixels, honouring the
/// [BoxFit.contain] letterbox (returns null when the tap lands on the padding).
///
/// Top-level + pure so the geometry is unit-testable without rasterizing.
Offset? mapTapToImage({
  required Offset local,
  required Size layoutSize,
  required int imageWidth,
  required int imageHeight,
}) {
  if (imageWidth < 1 || imageHeight < 1) return null;
  final iw = imageWidth.toDouble();
  final ih = imageHeight.toDouble();
  final scale = (layoutSize.width / iw) < (layoutSize.height / ih)
      ? layoutSize.width / iw
      : layoutSize.height / ih;
  final drawnW = iw * scale;
  final drawnH = ih * scale;
  final dx = (layoutSize.width - drawnW) / 2;
  final dy = (layoutSize.height - drawnH) / 2;

  final imageX = (local.dx - dx) / scale;
  final imageY = (local.dy - dy) / scale;
  if (imageX < 0 || imageY < 0 || imageX >= iw || imageY >= ih) return null;
  return Offset(imageX, imageY);
}

class _BucketPaintPainter extends CustomPainter {
  const _BucketPaintPainter({this.fillLayer, this.barrier});

  final ui.Image? fillLayer;
  final ui.Image? barrier;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (fillLayer != null) {
      paintImage(canvas: canvas, rect: rect, image: fillLayer!, fit: BoxFit.contain);
    }
    if (barrier != null) {
      // Darken keeps black line art crisp over the fill without a white paper
      // pass hiding the colored regions beneath it.
      canvas.saveLayer(rect, Paint()..blendMode = BlendMode.darken);
      paintImage(canvas: canvas, rect: rect, image: barrier!, fit: BoxFit.contain);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BucketPaintPainter oldDelegate) =>
      oldDelegate.fillLayer != fillLayer || oldDelegate.barrier != barrier;
}
