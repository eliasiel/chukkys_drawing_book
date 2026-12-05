import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../app/route_observer.dart';
import '../../core/constants/asset_paths.dart';
import '../../core/constants/ui_config.dart';
import '../../core/theme/app_theme.dart';
import '../../services/audio_service.dart';
import '../../widgets/pressable_scale_wrapper.dart';
import '../drawing/presentation/drawing_screen.dart';
import 'free_drawing_papers.dart';
import 'paper_color_label.dart';

const _titleFont = 'LuckiestGuy';

/// Picks a paper color, then opens [DrawingScreen.free].
class FreeDrawingColorScreen extends StatefulWidget {
  const FreeDrawingColorScreen({super.key});

  @override
  State<FreeDrawingColorScreen> createState() => _FreeDrawingColorScreenState();
}

class _FreeDrawingColorScreenState extends State<FreeDrawingColorScreen>
    with RouteAware {
  bool _routeSubscribed = false;
  int _carouselPage = 0;

  void _openFreeCanvas(FreeDrawingPaper paper) {
    context.read<AudioService>().playMenuUiTap();
    context.read<AudioService>().stop();
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => DrawingScreen.free(paper: paper),
        transitionsBuilder: (_, a, __, c) =>
            FadeTransition(opacity: a, child: c),
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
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
  void didPopNext() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AudioService>().playIntroMenuForNavigationLayer();
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final h  = size.height;
    final w  = size.width;
    final titleSz  = (h * 0.08).clamp(20.0, 34.0);
    final padding  = (h * 0.03).clamp(12.0, 24.0);
    // Card width vs gap: lower viewportFraction = more space between pages (more neighbor peek).
    // paperCardWidthFraction < 1.0 insets the colored sheet inside each slot for extra air.
    const viewportFraction = 0.66;
    const paperAspect = 4 / 5;
    const paperCardWidthFraction = 0.86;
    // Extra pixels of card width beyond the scaled width (keep 0 unless closing a gap).
    const paperPageOverlapExtra = 0.0;
    final backBtnSz = (h * UIConfig.imageBackBtnMul)
        .clamp(UIConfig.imageBackBtnMin, UIConfig.imageBackBtnMax);
    return Scaffold(
      body: Container(
        width:  double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppTheme.introGradient),
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  SizedBox(height: padding * 0.35),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: padding * 1.2),
                    child: Text(
                      AppStrings.freeCanvasTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: _titleFont,
                        fontSize: titleSz,
                        height: 1.05,
                        color: const Color(0xFF37474F),
                        shadows: const [
                          Shadow(
                            color: Colors.white54,
                            offset: Offset(1, 1),
                            blurRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: padding * 0.25),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const dotsH = 28.0;
                        final maxCarouselH = constraints.maxHeight - dotsH;
                        final pageWidth = w * viewportFraction;
                        final cardWidth = pageWidth * paperCardWidthFraction +
                            2 * paperPageOverlapExtra;
                        final carouselHeight =
                            (cardWidth / paperAspect).clamp(180.0, maxCarouselH * 0.95);
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CarouselSlider.builder(
                              itemCount: FreeDrawingPapers.all.length,
                              options: CarouselOptions(
                                height: carouselHeight,
                                viewportFraction: viewportFraction,
                                enlargeCenterPage: false,
                                enableInfiniteScroll: true,
                                padEnds: true,
                                clipBehavior: Clip.none,
                                onPageChanged: (index, _) {
                                  final page =
                                      index % FreeDrawingPapers.all.length;
                                  if (page != _carouselPage) {
                                    context
                                        .read<AudioService>()
                                        .playCanvasUiTap();
                                  }
                                  setState(() => _carouselPage = page);
                                },
                              ),
                              itemBuilder: (context, index, realIndex) {
                                final choice = FreeDrawingPapers.all[index];
                                return OverflowBox(
                                  maxWidth: cardWidth,
                                  minWidth: cardWidth,
                                  maxHeight: carouselHeight,
                                  minHeight: carouselHeight,
                                  alignment: Alignment.center,
                                  child: SizedBox(
                                    width: cardWidth,
                                    height: carouselHeight,
                                    child: _PaperButton(
                                      label: choice.label,
                                      paper: choice.canvasColor,
                                      onTap: () => _openFreeCanvas(choice),
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children:
                                  List.generate(FreeDrawingPapers.all.length, (i) {
                                final active = i == _carouselPage;
                                return AnimatedContainer(
                                  duration:
                                      const Duration(milliseconds: 200),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  width: active ? 10 : 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    color: active
                                        ? const Color(0xFF546E7A)
                                        : const Color(0xFF546E7A)
                                            .withValues(alpha: 0.35),
                                  ),
                                );
                              }),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 8,
                top: 8,
                child: PressableScaleWrapper(
                  onTap: () {
                    context.read<AudioService>().playMenuUiTap();
                    Navigator.of(context).pop();
                  },
                  child: Container(
                    width: backBtnSz,
                    height: backBtnSz,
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
                      padding: EdgeInsets.all(backBtnSz * 0.12),
                      child: SvgPicture.asset(
                        AssetPaths.exitIcon,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaperButton extends StatelessWidget {
  final String label;
  final Color paper;
  final VoidCallback onTap;

  const _PaperButton({
    required this.label,
    required this.paper,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    final labelColor = labelColorForPaper(paper);
    final onDarkPaper = paper.computeLuminance() < 0.08;
    return Semantics(
      label: label,
      button: true,
      child: PressableScaleWrapper(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: paper,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(
              color: const Color(0xFF9E9E9E),
              width: 3,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: _titleFont,
                fontSize: (h * 0.085).clamp(28.0, 44.0),
                color: labelColor,
                shadows: onDarkPaper
                    ? const [
                        Shadow(
                          color: Color(0x40000000),
                          offset: Offset(0, 1),
                          blurRadius: 2,
                        ),
                      ]
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
