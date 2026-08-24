import 'package:flutter/material.dart';

import '../theme/adaptive.dart';
import '../theme/app_colors.dart';

/// Wraps every screen with the shared frosted-glass background so glass
/// cards have something translucent to sit on top of. The gradient follows
/// the active light/dark mode.
class GlassBackground extends StatelessWidget {
  final Widget child;
  const GlassBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors:
                  dark ? const [kBgTopDark, kBgBottomDark] : const [kBgTop, kBgBottom],
            ),
          ),
        ),
        Positioned(
          top: -80,
          left: -60,
          child: _blurBlob(220, kAccentDarkBlue.o(dark ? 0.35 : 0.18)),
        ),
        Positioned(
          top: 220,
          right: -100,
          child: _blurBlob(260, kAccentDarkBlueSoft.o(dark ? 0.30 : 0.14)),
        ),
        Positioned(
          bottom: -100,
          left: -60,
          child: _blurBlob(240, kAccentDarkBlue.o(dark ? 0.25 : 0.12)),
        ),
        child,
      ],
    );
  }

  Widget _blurBlob(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}
