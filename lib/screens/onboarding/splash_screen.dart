import 'package:flutter/material.dart';

import '../../services/app_data.dart';
import '../../services/permission_service.dart';
import '../../theme/app_colors.dart';
import '../app_root.dart';
import 'welcome_screen.dart';

class SplashScreen extends StatefulWidget {
  final bool goHome;
  const SplashScreen({super.key, this.goHome = false});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  bool _dataReady = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1100));
    final curve =
        CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    _scale = Tween(begin: 0.6, end: 1.0).animate(curve);
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();

    AppData.instance.init().then((_) {
      if (!mounted) return;
      setState(() => _dataReady = true);
    });

    Future.delayed(const Duration(milliseconds: 2200), () async {
      if (!mounted) return;
      // Returning users skip onboarding entirely: either it was completed
      // before, or SMS + contacts are already granted at the OS level.
      var goHome = widget.goHome || AppData.instance.onboardingDone;
      if (!goHome) {
        Future<bool> granted(Future<bool> p) =>
            p.timeout(const Duration(milliseconds: 250), onTimeout: () => false);
        try {
          goHome = await granted(PermissionService.hasSms) &&
              await granted(PermissionService.hasContacts);
        } catch (_) {}
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, _, _) =>
              goHome ? const AppRoot() : const WelcomeScreen(),
          transitionsBuilder: (_, animation, _, child) => FadeTransition(
            opacity: animation,
            child: child,
          ),
          transitionDuration: const Duration(milliseconds: 400),
        ),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kAccentDarkBlue,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                child: Container(
                  width: 108,
                  height: 108,
                  decoration: BoxDecoration(
                    color: Colors.white.o(0.08),
                    shape: BoxShape.circle,
                    border:
                        Border.all(color: Colors.white.o(0.25), width: 1.4),
                  ),
                  child: Icon(Icons.sms_rounded,
                      color: Colors.white, size: 52),
                ),
              ),
            ),
            const SizedBox(height: 22),
            FadeTransition(
              opacity: _fade,
              child: Text(
                'JerrySMS',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2),
              ),
            ),
            const SizedBox(height: 6),
            FadeTransition(
              opacity: _fade,
              child: Text('Advanced SMS · Contacts · Bulk Messaging',
                  style: TextStyle(color: Colors.white.o(0.7), fontSize: 12.5)),
            ),
            const SizedBox(height: 36),
            FadeTransition(
              opacity: _fade,
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Colors.white.o(0.8))),
              ),
            ),
            if (_dataReady) ...[
              const SizedBox(height: 10),
              Text('Ready',
                  style: TextStyle(color: Colors.white.o(0.5), fontSize: 11)),
            ],
          ],
        ),
      ),
    );
  }
}
