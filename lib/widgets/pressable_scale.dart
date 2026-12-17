import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

/// Subtle press feedback (scale down, spring back).
/// Keeps hit target/semantics of the wrapped child; does not block input.
class PressableScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final BorderRadius? borderRadius;
  final bool enabled;

  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.97,
    this.borderRadius,
    this.enabled = true,
  });

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    lowerBound: 0,
    upperBound: 1,
    value: 0,
  );
  late Animation<double> _scale = const AlwaysStoppedAnimation(1.0);

  @override
  void initState() {
    super.initState();
    _scale = Tween<double>(begin: 1.0, end: widget.pressedScale)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  }

  @override
  void didUpdateWidget(covariant PressableScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pressedScale != widget.pressedScale) {
      _scale = Tween<double>(begin: 1.0, end: widget.pressedScale).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _down(_) {
    if (!widget.enabled || (widget.onTap == null && widget.onLongPress == null)) return;
    if (AppMotion.reduceMotion(context)) return;
    _controller.animateTo(1, duration: AppMotion.micro, curve: Curves.easeOutCubic);
  }

  void _up(_) {
    if (_controller.value == 0) return;
    _controller.animateBack(0, duration: AppMotion.standard, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && (widget.onTap != null || widget.onLongPress != null);
    return Semantics(
      button: widget.onTap != null,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? _down : null,
        onTapUp: enabled ? _up : null,
        onTapCancel: enabled ? () => _up(null) : null,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) => Transform.scale(
            scale: _scale.value,
            child: child,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
