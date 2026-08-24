import 'package:flutter/material.dart';

import '../services/helpers.dart';
import '../theme/adaptive.dart';
import '../theme/app_colors.dart';

Widget avatarFor(String name, Color color, {double radius = 22, bool saved = true}) {
  return CircleAvatar(
    radius: radius,
    backgroundColor: color.o(saved ? 1 : 0.55),
    child: Text(
      initialsOf(name),
      style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.62),
    ),
  );
}

void showGlassSnack(BuildContext context, String message,
    {IconData icon = Icons.check_circle_rounded}) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: kAccentDarkBlue,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      content: Row(children: [
        Icon(icon, color: Colors.white, size: 18),
        const SizedBox(width: 10),
        Expanded(child: Text(message))
      ]),
      duration: const Duration(seconds: 2),
    ),
  );
}

/// Floating action button lifted above the floating glass bottom-nav pill
/// (inner tab scaffolds have no nav bar of their own, so a plain FAB would
/// render underneath it). Uses the adaptive accent so it stays visible in
/// dark mode.
class GlassFab extends StatelessWidget {
  final VoidCallback onPressed;
  final IconData icon;
  final String? label;

  const GlassFab(
      {super.key, required this.onPressed, required this.icon, this.label});

  @override
  Widget build(BuildContext context) {
    final Widget fab = label == null
        ? FloatingActionButton(
            heroTag: null,
            backgroundColor: context.cAccent,
            onPressed: onPressed,
            child: Icon(icon, color: Colors.white),
          )
        : FloatingActionButton.extended(
            heroTag: null,
            backgroundColor: context.cAccent,
            onPressed: onPressed,
            icon: Icon(icon, color: Colors.white),
            label: Text(label!,
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 92),
      child: fab,
    );
  }
}
