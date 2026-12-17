import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'services/app_data.dart';
import 'screens/app_root.dart';
import 'screens/onboarding/permissions_screen.dart';
import 'screens/onboarding/splash_screen.dart';
import 'screens/onboarding/welcome_screen.dart';
import 'theme/adaptive.dart';
import 'theme/app_motion.dart';
import 'theme/app_theme.dart';
import 'widgets/app_lock_gate.dart';
import 'widgets/app_messenger.dart';
import 'widgets/glass_background.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const JerrySmsApp());
}

class JerrySmsApp extends StatelessWidget {
  const JerrySmsApp({super.key});

  bool _resolveDark(BuildContext context, String preference) {
    switch (preference) {
      case 'dark':
        return true;
      case 'system':
        return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
      case 'light':
      default:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JerrySMS',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      theme: buildJerrySmsTheme(),
      darkTheme: buildJerrySmsTheme(dark: true),
      home: const SplashScreen(),
      routes: {
        '/welcome': (_) => const WelcomeScreen(),
        '/permissions': (_) => const PermissionsScreen(),
        '/main': (_) => const AppRoot(),
      },
      // Only appearance changes rebuild this layer. Model changes no longer
      // rebuild the whole app shell/glass background.
      builder: (context, appChild) => ValueListenableBuilder<String>(
        valueListenable: AppData.instance.appearance,
        builder: (context, preference, _) {
          final darkMode = _resolveDark(context, preference);
          final theme = buildJerrySmsTheme(dark: darkMode);
          final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
          return ModeSync(
            dark: darkMode,
            child: AnimatedTheme(
              data: theme,
              duration: reduceMotion ? Duration.zero : AppMotion.standard,
              curve: AppMotion.enter,
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness:
                      darkMode ? Brightness.light : Brightness.dark,
                  statusBarBrightness:
                      darkMode ? Brightness.dark : Brightness.light,
                ),
                child: MediaQuery.withClampedTextScaling(
                  // Keep accessibility font scaling, but never enough to burst
                  // the fixed-size nav bar / rows on small phones.
                  minScaleFactor: 0.9,
                  maxScaleFactor: 1.3,
                  child: GlassBackground(
                    child: AppLockGate(
                      child: appChild ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
