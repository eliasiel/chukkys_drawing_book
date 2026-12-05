import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../core/constants/asset_paths.dart';
import '../../core/constants/drawing_themes.dart';
import '../../core/constants/ui_config.dart';
import '../../data/saved_drawings_store.dart';
import '../../services/audio_service.dart';
import '../../widgets/pressable_scale_wrapper.dart';
import '../drawing/presentation/drawing_screen.dart';

/// Same display font as [ThemeSelectScreen] title.
const _themeTitleFontFamily = 'LuckiestGuy';

/// Stable hash so [Image.memory] rebuilds when saved PNG bytes change (grid reuse
/// could otherwise keep an old decoded bitmap).
int _thumbByteSignature(Uint8List bytes) {
  if (bytes.isEmpty) return 0;
  var h = bytes.length;
  final n = bytes.length;
  final span = n < 32 ? n : 32;
  for (var i = 0; i < span; i++) {
    h = h * 31 + bytes[i];
  }
  for (var i = n - span; i < n; i++) {
    if (i >= 0) h = h * 31 + bytes[i];
  }
  return h;
}

/// Shows all images belonging to [theme] in a scrollable grid.
class ImageSelectScreen extends StatelessWidget {
  final DrawingTheme theme;

  const ImageSelectScreen({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    final h           = MediaQuery.of(context).size.height;
    final titleSz     = (h * 0.1).clamp(36.0, 64.0);
    final gridSpacing = (h * 0.02).clamp(8.0, 16.0);
    final backBtnSz = (h * UIConfig.imageBackBtnMul)
        .clamp(UIConfig.imageBackBtnMin, UIConfig.imageBackBtnMax);

    return Scaffold(
      backgroundColor: theme.cardColor,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(theme.imageSelectBackground),
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: EdgeInsets.only(
                      top:    gridSpacing * 0.6,
                      left:   gridSpacing * 1.2,
                      right:  gridSpacing * 1.2,
                      bottom: gridSpacing * 0.35,
                    ),
                    child: Center(
                      child: Text(
                        theme.name,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: _themeTitleFontFamily,
                          fontSize:   titleSz,
                          height:     1.02,
                          color:      Colors.white,
                          shadows: const [
                            Shadow(
                              color: Color(0x66000000),
                              offset: Offset(0, 3),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: gridSpacing * 1.5),
                      child: GridView.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount:  UIConfig.imageGridCols,
                          mainAxisSpacing:  gridSpacing,
                          crossAxisSpacing: gridSpacing,
                          childAspectRatio: 1,
                        ),
                        itemCount: theme.images.length,
                        itemBuilder: (context, index) {
                          final path = theme.images[index];
                          return _ImageCard(
                            imagePath:    path,
                            theme:        theme,
                            gridSpacing:  gridSpacing,
                          );
                        },
                      ),
                    ),
                  ),
                  SizedBox(height: gridSpacing * 0.5),
                ],
              ),

              // Back button — returns to the theme selection screen.
              Positioned(
                top: 8, left: 8,
                child: PressableScaleWrapper(
                  onTap: () {
                    context.read<AudioService>().playMenuUiTap();
                    Navigator.maybePop(context);
                  },
                  child: Container(
                    width: backBtnSz, height: backBtnSz,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color:      Colors.black.withValues(alpha: 0.15),
                          blurRadius: 10, spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(backBtnSz * 0.12),
                      child: SvgPicture.asset(AssetPaths.exitIcon, fit: BoxFit.contain),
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

/// Single card in the image-select grid.
///
/// Must be stateful so we can call [setState] after returning from
/// [DrawingScreen]; that forces a fresh [SavedDrawingsStore] check and
/// updates the thumbnail without replacing the whole route.
class _ImageCard extends StatefulWidget {
  final String       imagePath;
  final DrawingTheme theme;
  final double       gridSpacing;

  const _ImageCard({
    required this.imagePath,
    required this.theme,
    required this.gridSpacing,
  });

  @override
  State<_ImageCard> createState() => _ImageCardState();
}

class _ImageCardState extends State<_ImageCard> {
  Future<void> _openDrawing() async {
    if (mounted) context.read<AudioService>().playMenuUiTap();
    await Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder:        (_, __, ___) => DrawingScreen.thematic(
              imagePath: widget.imagePath,
              theme:     widget.theme,
            ),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
    // Re-check the store once we're back — the drawing may have been saved.
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final thumbBytes = SavedDrawingsStore.getThumb(widget.imagePath);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openDrawing,
      child: Container(
        decoration: BoxDecoration(
          color:        Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color:      Colors.black.withValues(alpha: 0.1),
              blurRadius: 8,
              offset:     const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: EdgeInsets.all(widget.gridSpacing * 0.75),
            child: thumbBytes != null
                ? Image.memory(
                    thumbBytes,
                    key: ValueKey(_thumbByteSignature(thumbBytes)),
                    fit: BoxFit.cover,
                    gaplessPlayback: false,
                  )
                : SvgPicture.asset(widget.imagePath, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}
