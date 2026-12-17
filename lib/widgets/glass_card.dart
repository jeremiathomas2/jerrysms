import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/adaptive.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import 'pressable_scale.dart';

/// Core reusable frosted-glass container. Fill, border and shadow adapt to
/// the active light/dark mode.
///
/// Performance: set [blur] to 0 for list rows/bubbles to avoid expensive
/// per-item BackdropFilter (kept for floating bars/sheets/dialogs).
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;
  final double opacity;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? tint;
  final bool pressable;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 20,
    // Flat by default: real blur is opt-in for floating chrome only.
    this.blur = 0,
    this.opacity = 0.55,
    this.onTap,
    this.onLongPress,
    this.tint,
    this.pressable = true,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final reduceTransparency = AppMotion.reduceTransparency(context);
    final fill = tint ?? (dark ? kSurfaceDark : Colors.white);
    final borderColor = dark ? Colors.white.o(0.16) : Colors.white.o(0.6);
    final effectiveOpacity = reduceTransparency
        ? (opacity + 0.25).clamp(0.0, 0.96)
        : opacity;

    Widget card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fill.o(effectiveOpacity),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.o(dark ? 0.28 : 0.05),
            blurRadius: blur > 0 ? 20 : 10,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );

    final useBlur = blur > 0 && !reduceTransparency;
    if (useBlur) {
      card = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: card,
        ),
      );
    } else {
      card = ClipRRect(borderRadius: BorderRadius.circular(radius), child: card);
    }

    final interactive = onTap != null || onLongPress != null;
    if (!interactive) {
      // Repaint boundary helps when used in animated/floating areas.
      return RepaintBoundary(child: card);
    }

    final tappable = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        onLongPress: onLongPress,
        child: card,
      ),
    );

    // Per-item press controllers are expensive in long lists; only opt in on
    // elevated/floating cards.
    if (!pressable || blur == 0 || AppMotion.reduceMotion(context)) {
      return tappable;
    }
    return PressableScale(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(radius),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        child: card,
      ),
    );
  }
}
