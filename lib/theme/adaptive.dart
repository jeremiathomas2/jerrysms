import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Propagates the current light/dark selection (from AppData settings) to
/// every color decision in the widget tree. Rebuilt from MaterialApp.builder
/// whenever the settings change.
class ModeSync extends InheritedWidget {
  final bool dark;
  const ModeSync({super.key, required this.dark, required super.child});

  static ModeSync? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ModeSync>();

  @override
  bool updateShouldNotify(ModeSync oldWidget) => oldWidget.dark != dark;
}

extension CtxMode on BuildContext {
  bool get isDark => ModeSync.of(this)?.dark ?? false;

  /// Primary text/icon color on glass surfaces.
  Color get cTxt => isDark ? kTextDark : kTextLight;

  /// Secondary text color (labels, subtitles).
  Color get cSoft => isDark ? kTextSoftDark : Colors.black54;

  /// Faint text color (timestamps, hints, disabled).
  Color get cFaint => isDark ? kTextFaintDark : Colors.black45;

  /// Frosted card fill color (pre-opacity).
  Color get cSurface => isDark ? kSurfaceDark : Colors.white;

  /// Vivid interactive accent (FABs, primary buttons, selected chips).
  Color get cAccent => isDark ? kAccentBright : kAccentDarkBlue;
}

/// Pure fade transition used for all page routes.
class FadePageTransitionsBuilder extends PageTransitionsBuilder {
  const FadePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
      child: child,
    );
  }
}
