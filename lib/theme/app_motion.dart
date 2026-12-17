import 'package:flutter/material.dart';

/// Central motion tokens for JerrySMS.
///
/// Guidelines (Apple HIG motion/gestures, applied as Flutter principles):
/// - motion.md: motion explains change and preserves context; avoid decorative motion.
/// - accessibility.md: respect reduced motion (cross-fade/instant, same end state).
/// - gestures.md / sheets.md: drag-release uses springs; actions feel interruptible.
class AppMotion {
  AppMotion._();

  // Durations (keep frequent actions ~150ms or shorter).
  static const Duration micro = Duration(milliseconds: 140);
  static const Duration standard = Duration(milliseconds: 240);
  static const Duration large = Duration(milliseconds: 360);

  // Curves.
  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve emphasize = Curves.easeOutBack;

  // Springs for drag-release / sheets / tab indicator.
  static const SpringDescription spring = SpringDescription(
    mass: 1.0,
    stiffness: 420,
    damping: 32,
  );

  static const SpringDescription springSnappy = SpringDescription(
    mass: 0.9,
    stiffness: 520,
    damping: 34,
  );

  /// Returns true when animations should be minimized.
  static bool reduceMotion(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  /// Returns true when translucent blur should be reduced.
  static bool reduceTransparency(BuildContext context) =>
      MediaQuery.maybeOf(context)?.highContrast ?? false;

  static Duration duration(BuildContext context, Duration normal) =>
      reduceMotion(context) ? Duration.zero : normal;
}
