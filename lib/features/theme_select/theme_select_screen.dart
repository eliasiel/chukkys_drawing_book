import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../app/route_observer.dart';
import '../../core/constants/asset_paths.dart';
import '../../core/constants/drawing_themes.dart';
import '../../core/constants/ui_config.dart';
import '../../core/theme/app_theme.dart';
import '../../services/audio_service.dart';
import '../image_select/image_select_screen.dart';
import '../../widgets/pressable_scale_wrapper.dart';
import '../../widgets/theme_close_x_button.dart';

/// Registered in [pubspec.yaml] as `assets/Fonts/LuckiestGuy-Regular.ttf`.
const _themeNameFontFamily = 'LuckiestGuy';

/// The entry screen that lists all available coloring-book themes.
/// Tapping a theme card opens [ImageSelectScreen] for that theme.
class ThemeSelectScreen extends StatefulWidget {
  const ThemeSelectScreen({super.key});

  @override
  State<ThemeSelectScreen> createState() => _ThemeSelectScreenState();
}

class _ThemeSelectScreenState extends State<ThemeSelectScreen> with RouteAware {
  bool _routeSubscribed = false;

  void _playThemeSelectionMusic() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AudioService>().playIntroMenuForNavigationLayer();
    });
  }

  @override
  void initState() {
    super.initState();
    // First launch: route is already current before [RouteAware] subscription runs,
    // so [didPopNext] alone would not fire here.
    _playThemeSelectionMusic();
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
  void didPopNext() => _playThemeSelectionMusic();

  @override
  Widget build(BuildContext context) {
    final h           = MediaQuery.of(context).size.height;
    final w           = MediaQuery.of(context).size.width;
    final titleSz     = (h * 0.08).clamp(18.0, 32.0);
    final padding     = (h * 0.025).clamp(10.0, 20.0);
    final exitSz = (h * UIConfig.themeExitBtnMul)
        .clamp(UIConfig.themeExitBtnMin, UIConfig.themeExitBtnMax);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.introGradient),
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  SizedBox(height: padding),
                  Text(
                    'Pick a drawing to color!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: _themeNameFontFamily,
                      fontSize:   titleSz,
                      height:     1.05,
                      color:      const Color(0xFF37474F),
                      shadows: const [
                        Shadow(
                          color: Colors.white54,
                          offset: Offset(1, 1),
                          blurRadius: 2,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: padding),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: padding * 2),
                      child: _ThemeGrid(
                        screenH: h,
                        screenW: w,
                      ),
                    ),
                  ),
                  SizedBox(height: padding),
                ],
              ),

              // Back to mode selection (if we were pushed from there).
              if (Navigator.of(context).canPop())
                Positioned(
                  top: 8,
                  left: 8,
                  child: PressableScaleWrapper(
                    onTap: () {
                      context.read<AudioService>().playMenuUiTap();
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      width: exitSz,
                      height: exitSz,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(exitSz * 0.12),
                        child: SvgPicture.asset(
                          AssetPaths.exitIcon,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),
              // Exit app
              Positioned(
                top: 8, right: 8,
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

/// Responsive grid of theme cards (theme color + CanvasMenu preview icon).
class _ThemeGrid extends StatelessWidget {
  final double   screenH;
  final double   screenW;

  const _ThemeGrid({
    required this.screenH,
    required this.screenW,
  });

  @override
  Widget build(BuildContext context) {
    final spacing = (screenH * 0.025).clamp(8.0, 18.0);

    return GridView.builder(
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: (screenW * 0.38).clamp(160.0, 300.0),
        mainAxisSpacing:    spacing,
        crossAxisSpacing:   spacing,
        childAspectRatio:   0.82,
      ),
      itemCount:   DrawingThemes.all.length,
      itemBuilder: (_, i) {
        final theme = DrawingThemes.all[i];
        return _ThemeCard(theme: theme);
      },
    );
  }
}

/// A single theme card: [DrawingTheme.cardColor] + matching CanvasMenu icon.
class _ThemeCard extends StatelessWidget {
  final DrawingTheme theme;

  const _ThemeCard({
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    final pad = (h * 0.04).clamp(14.0, 28.0);

    return Semantics(
      label: '${theme.name} theme',
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          context.read<AudioService>().playMenuUiTap();
          Navigator.push(
            context,
            PageRouteBuilder(
              pageBuilder: (_, __, ___) => ImageSelectScreen(theme: theme),
              transitionsBuilder: (_, anim, __, child) =>
                  FadeTransition(opacity: anim, child: child),
              transitionDuration: const Duration(milliseconds: 350),
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: theme.cardColor.withValues(alpha: 0.45),
                blurRadius: 18,
                spreadRadius: 2,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.all(pad),
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 10,
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(pad * 0.42),
                    child: SvgPicture.asset(
                      theme.previewImage,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
