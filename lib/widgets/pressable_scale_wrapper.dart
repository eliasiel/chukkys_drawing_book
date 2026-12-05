import 'package:flutter/material.dart';

import '../core/constants/ui_config.dart';

/// Short scale-down on press for circular back / close controls.
class PressableScaleWrapper extends StatefulWidget {
  const PressableScaleWrapper({
    super.key,
    required this.child,
    required this.onTap,
  });

  final Widget child;
  final VoidCallback onTap;

  @override
  State<PressableScaleWrapper> createState() => _PressableScaleWrapperState();
}

class _PressableScaleWrapperState extends State<PressableScaleWrapper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: UIConfig.navButtonPressInMs),
      reverseDuration: Duration(milliseconds: UIConfig.navButtonPressOutMs),
    );
    _scale = Tween<double>(begin: 1.0, end: UIConfig.navButtonPressScale).animate(
      CurvedAnimation(parent: _c, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _c.forward(),
      onTapUp: (_) => _c.reverse(),
      onTapCancel: () => _c.reverse(),
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _scale,
        builder: (_, child) => Transform.scale(
          scale: _scale.value,
          alignment: Alignment.center,
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}
