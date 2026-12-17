import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../theme/app_colors.dart';
import 'permissions_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween(begin: const Offset(0, 0.08), end: Offset.zero)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toPermissions() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PermissionsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: context.isDark ? const [kBgTopDark, kBgBottomDark] : const [kBgTop, kBgBottom],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            // Scroll-safe so the intro still works on small phones and in
            // landscape, where the column alone would overflow.
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: FadeTransition(
                      opacity: _fade,
                      child: SlideTransition(
                        position: _slide,
                        child: Column(
                          children: [
                            const Spacer(flex: 2),
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                Positioned(
                                  top: -46,
                                  right: -30,
                                  child: _orb(90, kAccentDarkBlue.o(0.16)),
                                ),
                                Positioned(
                                  bottom: -40,
                                  left: -34,
                                  child: _orb(110, kAccentDarkBlueSoft.o(0.14)),
                                ),
                                Container(
                                  width: 132,
                                  height: 132,
                                  decoration: BoxDecoration(
                                    color: kAccentDarkBlue.o(0.9),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(Icons.sms_rounded,
                                      color: Colors.white, size: 62),
                                ),
                              ],
                            ),
                            const SizedBox(height: 26),
                            RichText(
                              textAlign: TextAlign.center,
                              text: TextSpan(
                                style: TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w900,
                                    height: 1.25,
                                    color: context.cTxt),
                                children: [
                                  TextSpan(text: 'Messaging made\n'),
                                  TextSpan(
                                      text: 'effortless',
                                      style:
                                          TextStyle(color: Color(0xFF4A7FB5))),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'JerrySMS brings together your conversations, contacts, '
                              'groups and powerful bulk campaigns — all wrapped in a '
                              'clean, fast experience.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.6,
                                  color: context.cSoft),
                            ),
                            const SizedBox(height: 26),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _featureChip(Icons.groups_rounded, 'Groups'),
                                const SizedBox(width: 8),
                                _featureChip(Icons.campaign_rounded, 'Bulk SMS'),
                                const SizedBox(width: 8),
                                _featureChip(Icons.sim_card_rounded, 'Dual SIM'),
                              ],
                            ),
                            const Spacer(flex: 3),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: context.cAccent,
                                    foregroundColor: Colors.white,
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 17),
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(18))),
                                onPressed: _toPermissions,
                                child: Text('Get Started',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800, fontSize: 15.5)),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextButton(
                              onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(
                                    builder: (_) => const PermissionsScreen()),
                                (_) => false,
                              ),
                              child: Text('Skip',
                                  style: TextStyle(
                                      color: context.cSoft,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _orb(double size, Color color) => Container(
      width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: color));

  Widget _featureChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: context.cSurface.o(0.65),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: context.isDark ? Colors.white.o(0.16) : Colors.white.o(0.8)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: context.cTxt),
        const SizedBox(width: 5),
        Text(label,
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: context.cTxt)),
      ]),
    );
  }
}
