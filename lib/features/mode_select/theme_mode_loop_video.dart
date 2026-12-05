import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../app/intro_warmup.dart';
import '../../app/route_observer.dart';
import '../../core/constants/asset_paths.dart';

/// Plays a looping MP4 from [assetPath] (muted) on a mode-select card.
///
/// Each instance owns its [VideoPlayerController] and initializes asynchronously.
class ThemeModeLoopVideo extends StatefulWidget {
  final double size;
  final String assetPath;
  final bool clipOval;
  /// Preloaded on [IntroWarmup] during startup (optional).
  final VideoPlayerController? warmedController;

  const ThemeModeLoopVideo({
    super.key,
    required this.size,
    this.assetPath = AssetPaths.modeSelectThemeDrawingAnimation,
    this.clipOval = true,
    this.warmedController,
  });

  @override
  State<ThemeModeLoopVideo> createState() => _ThemeModeLoopVideoState();
}

class _ThemeModeLoopVideoState extends State<ThemeModeLoopVideo>
    with RouteAware, WidgetsBindingObserver {
  late VideoPlayerController _controller;
  late final bool _ownsController;
  bool _ready = false;
  bool _routeSubscribed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final warmed = widget.warmedController ??
        IntroWarmup.takeCardController(widget.assetPath);
    if (warmed != null && warmed.value.isInitialized) {
      _controller = warmed;
      _ownsController = true;
      _ready = true;
      _controller.play();
      return;
    }

    _ownsController = true;
    _controller = VideoPlayerController.asset(
      widget.assetPath,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    )
      ..setLooping(true)
      ..setVolume(0);

    _controller.initialize().then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      _controller.play();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_ready || !mounted) return;
    // Pause before the surface / native player is torn down (avoids stale texture + plugin errors).
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      try {
        _controller.pause();
      } catch (_) {}
      return;
    }
    if (state == AppLifecycleState.resumed) {
      final route = ModalRoute.of(context);
      final onTop = route?.isCurrent ?? true;
      if (onTop) {
        try {
          _controller.play();
        } catch (_) {}
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_routeSubscribed) {
      final route = ModalRoute.of(context);
      if (route is PageRoute) {
        appRouteObserver.subscribe(this, route);
        _routeSubscribed = true;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_routeSubscribed) {
      appRouteObserver.unsubscribe(this);
      _routeSubscribed = false;
    }
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  void didPushNext() {
    if (_ready) {
      try {
        _controller.pause();
      } catch (_) {}
    }
  }

  @override
  void didPopNext() {
    if (_ready && mounted) {
      try {
        _controller.play();
      } catch (_) {}
    }
  }

  Widget _clip(Widget child) {
    if (widget.clipOval) return ClipOval(child: child);
    final r = (widget.size * 0.12).clamp(8.0, 20.0);
    return ClipRRect(borderRadius: BorderRadius.circular(r), child: child);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    // Same neutral tile as [_ModeSelectVideoPlaceholder] — no spinner so the
    // entrance animation does not flash a loading indicator when videos mount.
    if (!_ready || !_controller.value.isInitialized) {
      return SizedBox(
        width: s,
        height: s,
        child: _clip(
          const ColoredBox(
            color: Colors.white24,
            child: SizedBox.expand(),
          ),
        ),
      );
    }

    final sz = _controller.value.size;
    return SizedBox(
      width: s,
      height: s,
      child: _clip(
        FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: sz.width,
            height: sz.height,
            child: VideoPlayer(_controller),
          ),
        ),
      ),
    );
  }
}
