import 'package:flutter/material.dart';

import 'adaptive.dart';
import 'app_colors.dart';

ThemeData buildJerrySmsTheme({bool dark = false}) {
  final surface = dark ? kSurfaceDark : kPrimaryWhite;
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: Colors.transparent,
    // No fontFamily override: use the system (platform default) font.
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: kAccentDarkBlue,
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: dark ? kAccentBright : kAccentDarkBlue,
      secondary: kAccentDarkBlueSoft,
      surface: surface,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      foregroundColor: dark ? kTextDark : kAccentDarkBlue,
      centerTitle: false,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: surface,
    ),
    timePickerTheme: TimePickerThemeData(backgroundColor: surface),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadePageTransitionsBuilder(),
        TargetPlatform.iOS: FadePageTransitionsBuilder(),
        TargetPlatform.windows: FadePageTransitionsBuilder(),
        TargetPlatform.macOS: FadePageTransitionsBuilder(),
        TargetPlatform.linux: FadePageTransitionsBuilder(),
      },
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.white
            : (dark ? kTextSoftDark : Colors.white),
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? (dark ? kAccentBright : kAccentDarkBlue)
            : (dark ? Colors.white.o(0.22) : Colors.black26),
      ),
    ),
  );
}
