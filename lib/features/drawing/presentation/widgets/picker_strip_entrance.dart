import 'package:flutter/material.dart';

/// Subtle slide-up and fade when shape/glyph/sticker bottom strips open or close.
/// Keeps the last [child] on screen while the dismiss animation runs.
class PickerStripEntrance extends StatefulWidget {
  final bool visible;
  final Widget child;

  const PickerStripEntrance({
    super.key,
    required this.visible,
    required this.child,
  });

  @override
  State<PickerStripEntrance> createState() => _PickerStripEntranceState();
}

class _PickerStripEntranceState extends State<PickerStripEntrance>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 280);

  late final AnimationController _c;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  Widget? _heldChild;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: _duration);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _c,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    _fade = CurvedAnimation(
      parent: _c,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );
    if (widget.visible) {
      _heldChild = widget.child;
      _c.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant PickerStripEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible) {
      _heldChild = widget.child;
      if (!oldWidget.visible) {
        _c.forward(from: 0);
      }
      return;
    }

    if (oldWidget.visible) {
      _c.reverse().then((_) {
        if (!mounted || widget.visible) return;
        setState(() => _heldChild = null);
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible &&
        !_c.isAnimating &&
        _c.status == AnimationStatus.dismissed) {
      return const SizedBox.shrink();
    }

    final child = _heldChild ?? widget.child;

    return ClipRect(
      child: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _fade,
          child: child,
        ),
      ),
    );
  }
}
