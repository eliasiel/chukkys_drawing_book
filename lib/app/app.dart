import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../core/constants/asset_paths.dart';
import '../core/constants/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../features/mode_select/mode_select_screen.dart';
import '../services/audio_service.dart';
import 'intro_readiness.dart';
import 'intro_warmup.dart';
import 'route_observer.dart';

/// Root [MaterialApp] for Chukky's Drawing Book. Theme, title and initial route.
///
/// One [AudioService] for the whole app so theme music keeps playing across
/// theme → image pick, and drawing music replaces it on the same player.
class ChukkysDrawingBookApp extends StatelessWidget {
  const ChukkysDrawingBookApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Provider<AudioService>(
      create: (_) => AudioService(),
      dispose: (_, s) => s.dispose(),
      child: const _AppAudioLifecycleScope(),
    );
  }
}

class _AppAudioLifecycleScope extends StatefulWidget {
  const _AppAudioLifecycleScope();

  @override
  State<_AppAudioLifecycleScope> createState() =>
      _AppAudioLifecycleScopeState();
}

class _AppAudioLifecycleScopeState extends State<_AppAudioLifecycleScope>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    context.read<AudioService>().handleLifecycle(state);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      navigatorObservers: [appRouteObserver],
      home: const _IntroSequenceGate(),
    );
  }
}

enum _StartupPhase { intro, menu }

/// Intro video alone → menu (no separate loading screen).
class _IntroSequenceGate extends StatefulWidget {
  const _IntroSequenceGate();

  @override
  State<_IntroSequenceGate> createState() => _IntroSequenceGateState();
}

class _IntroSequenceGateState extends State<_IntroSequenceGate>
    with RouteAware {
  static bool _hasPlayedInThisSession = false;

  _StartupPhase _phase = _StartupPhase.intro;
  VideoPlayerController? _controller;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    IntroReadiness.modeSelectVideos.value = false;
    IntroReadiness.themeCards.value = false;

    if (_hasPlayedInThisSession) {
      _phase = _StartupPhase.menu;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        IntroReadiness.allowModeSelectVideos();
        IntroReadiness.allowThemeEntrance();
        unawaited(context.read<AudioService>().playIntroMenuForNavigationLayer());
      });
      return;
    }
    unawaited(_runStartup());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    appRouteObserver.unsubscribe(this);
    _controller?.removeListener(_onVideoTick);
    unawaited(IntroWarmup.disposeAll());
    super.dispose();
  }

  @override
  void didPushNext() {
    _finishIntro();
  }

  Future<void> _runStartup() async {
    final introOk = await IntroWarmup.loadAll();
    if (_disposed || !mounted) return;

    if (!introOk || IntroWarmup.introController == null) {
      _enterMenu(skipIntro: true);
      return;
    }

    _controller = IntroWarmup.introController;
    _controller!.addListener(_onVideoTick);

    if (mounted) setState(() {});
    unawaited(context.read<AudioService>().playIntroMenuMusicContinue());
    try {
      await _controller!.play();
    } catch (_) {
      _finishIntro();
    }
  }

  void _onVideoTick() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (_phase != _StartupPhase.intro) return;

    final duration = controller.value.duration;
    if (duration > Duration.zero &&
        controller.value.position >= duration - const Duration(milliseconds: 80)) {
      _finishIntro();
    }
  }

  void _finishIntro() {
    if (_phase == _StartupPhase.menu || !mounted || _disposed) return;
    _hasPlayedInThisSession = true;
    _controller?.removeListener(_onVideoTick);
    try {
      _controller?.pause();
    } catch (_) {}
    unawaited(IntroWarmup.disposeIntro());
    _controller = null;
    _enterMenu(skipIntro: false);
  }

  void _enterMenu({required bool skipIntro}) {
    if (!mounted || _disposed) return;
    IntroReadiness.allowModeSelectVideos();
    IntroReadiness.allowThemeEntrance();
    setState(() => _phase = _StartupPhase.menu);
    if (skipIntro) {
      unawaited(context.read<AudioService>().playIntroMenuForNavigationLayer());
    }
  }

  @override
  Widget build(BuildContext context) {
    return switch (_phase) {
      _StartupPhase.intro => _IntroOnlyView(controller: _controller),
      _StartupPhase.menu => const ModeSelectScreen(),
    };
  }
}

/// Intro plays alone on the menu gradient — menu is not mounted underneath.
class _IntroOnlyView extends StatelessWidget {
  final VideoPlayerController? controller;

  const _IntroOnlyView({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.introGradient),
        child: c != null && c.value.isInitialized
            ? _IntroCoverVideo(controller: c)
            : const ColoredBox(color: Color(0xFF0B1426)),
      ),
    );
  }
}

/// Matches [Image.asset] + [BoxFit.cover] on [Positioned.fill] (PNG intro path).
class _IntroCoverVideo extends StatelessWidget {
  final VideoPlayerController controller;

  const _IntroCoverVideo({required this.controller});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final maxH = constraints.maxHeight;
        const sourceW = AssetPaths.introVideoWidth;
        const sourceH = AssetPaths.introVideoHeight;
        final scale = (maxW / sourceW) > (maxH / sourceH)
            ? maxW / sourceW
            : maxH / sourceH;
        return Center(
          child: SizedBox(
            width: sourceW * scale,
            height: sourceH * scale,
            child: VideoPlayer(controller),
          ),
        );
      },
    );
  }
}
