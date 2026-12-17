import 'package:flutter/material.dart';

import '../../services/app_data.dart';
import '../../services/permission_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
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
  bool _leaving = false;
  bool _navigating = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    );
    _scale = Tween(begin: 0.6, end: 1.0).animate(curve);
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    // Keep a short branded minimum, but never wait a fixed multi-second delay.
    final minimumVisible = Future<void>.delayed(
      const Duration(milliseconds: 350),
    );
    final initData = AppData.instance.init();

    await Future.wait<void>([initData, minimumVisible]);
    if (!mounted || _navigating) return;
    if (mounted) setState(() => _dataReady = true);

    var goHome = widget.goHome || AppData.instance.onboardingDone;
    if (!goHome) {
      Future<bool> granted(Future<bool> p) =>
          p.timeout(const Duration(milliseconds: 250), onTimeout: () => false);
      // Permission checks are independent: run them together.
      final results = await Future.wait<bool>([
        granted(PermissionService.hasSms),
        granted(PermissionService.hasContacts),
      ]);
      goHome = results[0] && results[1];
    }

    if (!mounted || _navigating) return;
    _navigating = true;

    // Fade the splash chrome out first so its spinner never lingers on top of
    // the incoming screen while the new route fades in.
    setState(() => _leaving = true);
    await Future<void>.delayed(const Duration(milliseconds: 180));
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, _, _) =>
            goHome ? const AppRoot() : const WelcomeScreen(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 220),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppMotion.reduceMotion(context);
    return Scaffold(
      backgroundColor: kAccentDarkBlue,
      body: AnimatedOpacity(
        opacity: _leaving ? 0 : 1,
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: Center(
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
                      border: Border.all(
                        color: Colors.white.o(0.25),
                        width: 1.4,
                      ),
                    ),
                    child: const Icon(
                      Icons.sms_rounded,
                      color: Colors.white,
                      size: 52,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              FadeTransition(
                opacity: _fade,
                child: const Text(
                  'JerrySMS',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              FadeTransition(
                opacity: _fade,
                child: Text(
                  'Advanced SMS · Contacts · Bulk Messaging',
                  style: TextStyle(color: Colors.white.o(0.7), fontSize: 12.5),
                ),
              ),
              const SizedBox(height: 36),
              FadeTransition(
                opacity: _fade,
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.white.o(0.8),
                    ),
                  ),
                ),
              ),
              if (_dataReady) ...[
                const SizedBox(height: 10),
                Text(
                  'Ready',
                  style: TextStyle(color: Colors.white.o(0.5), fontSize: 11),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
