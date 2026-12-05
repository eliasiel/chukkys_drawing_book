import 'dart:math';

import 'package:flutter/material.dart';

/// Animated circular button used in the brushes panel.
/// Wiggles when [isLastTapped] is true and [wiggleCtrl] is animating.
class ToolCircleButton extends StatelessWidget {
  final Widget child;
  final bool isSelected;
  final Color accent;
  final double size;
  final VoidCallback onTap;
  final AnimationController wiggleCtrl;
  final bool isLastTapped;

  /// When set, fills the circle with this color (e.g. SVG artboard) instead of
  /// plain white / accent tint.
  final Color? backgroundFill;

  /// Size / border / shadow when [isSelected] changes (e.g. left bar transfer).
  final Duration layoutDuration;

  const ToolCircleButton({
    super.key,
    required this.child,
    required this.isSelected,
    required this.accent,
    required this.size,
    required this.onTap,
    required this.wiggleCtrl,
    required this.isLastTapped,
    this.backgroundFill,
    this.layoutDuration = const Duration(milliseconds: 200),
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Center(
        child: AnimatedBuilder(
          animation: wiggleCtrl,
          builder: (_, inner) {
            if (!isLastTapped || !wiggleCtrl.isAnimating) return inner!;
            final t = wiggleCtrl.value;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..rotateZ(sin(t * 3 * pi) * 0.12)
                // ignore: deprecated_member_use
                ..scale(1.0 + sin(t * pi) * 0.15),
              child: inner,
            );
          },
          child: AnimatedContainer(
            duration: layoutDuration,
            curve: Curves.easeOutCubic,
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: backgroundFill != null
                  ? (isSelected
                      ? Color.alphaBlend(
                          accent.withValues(alpha: 0.22),
                          backgroundFill!,
                        )
                      : backgroundFill!)
                  : (isSelected
                      ? accent.withValues(alpha: 0.15)
                      : Colors.white),
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? accent : Colors.grey.shade300,
                width: isSelected ? 3 : 1.5,
              ),
              boxShadow: [
                if (isSelected)
                  BoxShadow(
                    color: accent.withValues(alpha: 0.4),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
              ],
            ),
            child: ClipOval(
              child: Padding(
                padding: EdgeInsets.all(size * 0.06),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
