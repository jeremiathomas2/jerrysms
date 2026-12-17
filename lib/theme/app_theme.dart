import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_colors.dart';

ThemeData buildJerrySmsTheme({bool dark = false}) {
  final surface = dark ? kSurfaceDark : kPrimaryWhite;
  final onSurface = dark ? kTextDark : kAccentDarkBlue;
  final scheme = ColorScheme.fromSeed(
    seedColor: kAccentDarkBlue,
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: dark ? kAccentBright : kAccentDarkBlue,
    secondary: kAccentDarkBlueSoft,
    surface: surface,
    onSurface: onSurface,
    error: kFailRed,
  );

  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: Colors.transparent,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: dark ? kTextDark : kAccentDarkBlue,
      centerTitle: false,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface.o(0.96),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: TextStyle(
        color: onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: kAccentDarkBlue,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: surface,
      dialBackgroundColor: dark ? kBgTopDark : kBgTop,
    ),
    // Slide transitions for stack pushes (interactive feel) while keeping
    // Android back/predictive-back behavior through Navigator.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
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
    listTileTheme: ListTileThemeData(
      iconColor: onSurface,
      textColor: onSurface,
      minLeadingWidth: 24,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: dark ? kAccentBright : kAccentDarkBlue,
      selectionHandleColor: dark ? kAccentBright : kAccentDarkBlue,
      selectionColor: (dark ? kAccentBright : kAccentDarkBlue).o(0.25),
    ),
  );
}
