import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/constants/asset_paths.dart';

/// Colored lion fades in over the outline sheet while the outline wipes in
/// left-to-right (mode selection → themed coloring).
class ThemedLionModeIcon extends StatefulWidget {
  final double size;

  const ThemedLionModeIcon({super.key, required this.size});

  @override
  State<ThemedLionModeIcon> createState() => _ThemedLionModeIconState();
}

class _ThemedLionModeIconState extends State<ThemedLionModeIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _outlineClip;
  late final Animation<double> _colorOpacity;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _outlineClip = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.0, 0.58, curve: Curves.easeOutCubic),
    );
    _colorOpacity = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.33, 1.0, curve: Curves.easeInOutCubic),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _c.forward();
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          return Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: [
              // 1) Outline wipes in left-to-right like the picture is being drawn.
              ClipRect(
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: _outlineClip.value.clamp(0.0, 1.0),
                  child: SvgPicture.asset(
                    AssetPaths.modeSelectLionOutline,
                    fit: BoxFit.contain,
                    alignment: Alignment.center,
                  ),
                ),
              ),
              // 2) Colored art fades in on top (same silhouette as line art).
              IgnorePointer(
                child: Opacity(
                  opacity: _colorOpacity.value.clamp(0.0, 1.0),
                  child: SvgPicture.asset(
                    AssetPaths.iconLion,
                    fit: BoxFit.contain,
                    alignment: Alignment.center,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
