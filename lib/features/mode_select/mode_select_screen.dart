import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/intro_readiness.dart';
import '../../app/route_observer.dart';
import '../../core/constants/app_strings.dart';
import '../../core/constants/asset_paths.dart';
import '../../core/theme/app_theme.dart';
import '../../services/audio_service.dart';
import '../../widgets/theme_close_x_button.dart';
import '../free_drawing/free_drawing_color_screen.dart';
import 'theme_mode_loop_video.dart';
import '../theme_select/theme_select_screen.dart';

// Reuse theme title font
const _titleFont = 'LuckiestGuy';

/// First screen after the intro: pick themed coloring or free drawing.
class ModeSelectScreen extends StatefulWidget {
  const ModeSelectScreen({super.key});

  @override
  State<ModeSelectScreen> createState() => _ModeSelectScreenState();
}

class _ModeSelectScreenState extends State<ModeSelectScreen> with RouteAware {
  bool _routeSubscribed = false;

  @override
  void initState() {
    super.initState();
    // First menu BGM is started by [_IntroSequenceGate] when the intro video plays
    // together with [AssetPaths.introMusic] — not here (avoids music before intro).
  }

  /// Intro restarts only after exiting the drawing canvas (see [AudioService]).
  void _syncMenuMusic() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AudioService>().playIntroMenuForNavigationLayer();
    });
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
    appRouteObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() => _syncMenuMusic();

  @override
  Widget build(BuildContext context) {
    final h  = MediaQuery.sizeOf(context).height;
    final titleSz  = (h * 0.08).clamp(20.0, 36.0);
    final padding  = (h * 0.03).clamp(12.0, 24.0);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.introGradient),
        child: SafeArea(
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: padding * 2),
                child: Column(
                  children: [
                    SizedBox(height: padding * 0.5),
                    Text(
                      AppStrings.modeSelectTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: _titleFont,
                        fontSize:  titleSz,
                        height:    1.05,
                        color:     const Color(0xFF37474F),
                        shadows:   const [
                          Shadow(
                            color: Colors.white54,
                            offset: Offset(1, 1),
                            blurRadius: 2,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: padding * 1.2),
                    Expanded(
                      child: _ModeOptionsGrid(),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: ThemeCloseXButton(
                  screenH: h,
                  onTap:   SystemNavigator.pop,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeOptionsGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final h = MediaQuery.sizeOf(context).height;
    return LayoutBuilder(
      builder: (context, box) {
        final gap = w * 0.04;
        final cardW = (box.maxWidth - gap) / 2;
        final base =
            (h * 0.30).clamp(120.0, min(200.0, cardW * 0.94)).toDouble();
        final modeCardVideoSize =
            min(base * 1.7, cardW * 0.98).clamp(72.0, 400.0).toDouble();
        return ValueListenableBuilder<bool>(
          valueListenable: IntroReadiness.modeSelectVideos,
          builder: (context, videosAllowed, _) {
            final themedIcon = videosAllowed
                ? ThemeModeLoopVideo(size: modeCardVideoSize)
                : _ModeSelectVideoPlaceholder(
                    size: modeCardVideoSize,
                    clipOval: true,
                  );
            final freeIcon = videosAllowed
                ? ThemeModeLoopVideo(
                    size: modeCardVideoSize,
                    assetPath: AssetPaths.modeSelectFreeDrawingAnimation,
                    clipOval: false,
                  )
                : _ModeSelectVideoPlaceholder(
                    size: modeCardVideoSize,
                    clipOval: false,
                  );

            return Row(
              children: [
                Expanded(
                  child: _ModeCard(
                    label: AppStrings.modeThemedLabel,
                    customIcon: themedIcon,
                    accent: const Color(0xFFEC407A),
                    onTap: () {
                      context.read<AudioService>().playMenuUiTap();
                      Navigator.push(
                        context,
                        PageRouteBuilder(
                          pageBuilder: (_, __, ___) => const ThemeSelectScreen(),
                          transitionsBuilder: (_, anim, __, child) =>
                              FadeTransition(opacity: anim, child: child),
                          transitionDuration: const Duration(milliseconds: 350),
                        ),
                      );
                    },
                  ),
                ),
                SizedBox(width: w * 0.04),
                Expanded(
                  child: _ModeCard(
                    label: AppStrings.modeFreeLabel,
                    customIcon: freeIcon,
                    accent: const Color(0xFF42A5F5),
                    onTap: () {
                      context.read<AudioService>().playMenuUiTap();
                      Navigator.push(
                        context,
                        PageRouteBuilder(
                          pageBuilder: (_, __, ___) => const FreeDrawingColorScreen(),
                          transitionsBuilder: (_, anim, __, child) =>
                              FadeTransition(opacity: anim, child: child),
                          transitionDuration: const Duration(milliseconds: 350),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _ModeSelectVideoPlaceholder extends StatelessWidget {
  final double size;
  final bool clipOval;

  const _ModeSelectVideoPlaceholder({
    required this.size,
    required this.clipOval,
  });

  @override
  Widget build(BuildContext context) {
    final s = size;
    final child = const ColoredBox(
      color: Colors.white24,
      child: SizedBox.expand(),
    );
    if (clipOval) {
      return SizedBox(width: s, height: s, child: ClipOval(child: child));
    }
    final r = (s * 0.12).clamp(8.0, 20.0);
    return SizedBox(
      width: s,
      height: s,
      child: ClipRRect(borderRadius: BorderRadius.circular(r), child: child),
    );
  }
}

class _ModeCard extends StatelessWidget {
  final String   label;
  final IconData? icon;
  final Widget? customIcon;
  final Color    accent;
  final VoidCallback onTap;

  const _ModeCard({
    required this.label,
    this.icon,
    this.customIcon,
    required this.accent,
    required this.onTap,
  }) : assert(
          (icon != null && customIcon == null) ||
              (icon == null && customIcon != null),
        );

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    final body = (h * 0.12).clamp(20.0, 28.0);

    return Semantics(
      label: label,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color:      accent.withValues(alpha: 0.45),
                  blurRadius: 16,
                  spreadRadius: 1,
                  offset:   const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                customIcon ??
                    Icon(
                      icon!,
                      size: (h * 0.14).clamp(56.0, 96.0),
                      color: Colors.white,
                    ),
                SizedBox(height: h * 0.02),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: _titleFont,
                    fontSize:   body,
                    height:     1.05,
                    color:      Colors.white,
                    shadows: const [
                      Shadow(
                        color: Color(0x66000000),
                        offset: Offset(0, 2),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
