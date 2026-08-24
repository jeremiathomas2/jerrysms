import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'services/app_data.dart';
import 'screens/app_root.dart';
import 'screens/onboarding/permissions_screen.dart';
import 'screens/onboarding/splash_screen.dart';
import 'screens/onboarding/welcome_screen.dart';
import 'theme/adaptive.dart';
import 'theme/app_theme.dart';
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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JerrySMS',
      debugShowCheckedModeBanner: false,
      theme: buildJerrySmsTheme(),
      home: const SplashScreen(),
      routes: {
        '/welcome': (_) => const WelcomeScreen(),
        '/permissions': (_) => const PermissionsScreen(),
        '/main': (_) => const AppRoot(),
      },
      // Paints the shared frosted-glass gradient behind EVERY route so
      // transparent scaffolds (pushed screens included) never fall back to a
      // dark window background. The AnimatedBuilder + ModeSync + Theme stack
      // re-themes the whole tree the moment the light/dark setting changes,
      // and GlassBackground picks up the matching gradient.
      builder: (context, child) => AnimatedBuilder(
        animation: AppData.instance,
        builder: (context, _) {
          final darkMode = AppData.instance.darkMode;
          return ModeSync(
            dark: darkMode,
            child: Theme(
              data: buildJerrySmsTheme(dark: darkMode),
              child: GlassBackground(
                  child: child ?? const SizedBox.shrink()),
            ),
          );
        },
      ),
    );
  }
}
