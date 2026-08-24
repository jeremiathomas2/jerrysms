import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/adaptive.dart';
import '../theme/app_colors.dart';

/// Core reusable frosted-glass container. Fill, border and shadow adapt to
/// the active light/dark mode.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;
  final double opacity;
  final VoidCallback? onTap;
  final Color? tint;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 20,
    this.blur = 18,
    this.opacity = 0.55,
    this.onTap,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final fill = tint ?? (dark ? kSurfaceDark : Colors.white);
    final borderColor = dark ? Colors.white.o(0.14) : Colors.white.o(0.6);
    final card = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: fill.o(opacity),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: borderColor, width: 1.1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.o(dark ? 0.35 : 0.06),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: card,
      ),
    );
  }
}
