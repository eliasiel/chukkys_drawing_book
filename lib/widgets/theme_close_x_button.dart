import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../core/constants/asset_paths.dart';
import '../core/constants/ui_config.dart';
import '../services/audio_service.dart';
import 'pressable_scale_wrapper.dart';

/// Consistent “exit / close app” control (used on mode select, theme select, etc.).
class ThemeCloseXButton extends StatelessWidget {
  final double   screenH;
  final VoidCallback onTap;

  const ThemeCloseXButton({
    super.key,
    required this.screenH,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final exitSz = (screenH * UIConfig.themeExitBtnMul)
        .clamp(UIConfig.themeExitBtnMin, UIConfig.themeExitBtnMax);
    return PressableScaleWrapper(
      onTap: () {
        context.read<AudioService>().playMenuUiTap();
        onTap();
      },
      child: Container(
        width: exitSz,
        height: exitSz,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(exitSz * 0.12),
          child: SvgPicture.asset(
            AssetPaths.themeCloseXIcon,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}
