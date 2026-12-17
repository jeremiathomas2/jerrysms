import 'package:flutter/material.dart';

import '../services/helpers.dart';
import '../theme/adaptive.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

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

void showGlassSnack(
  BuildContext context,
  String message, {
  IconData icon = Icons.check_circle_rounded,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 3),
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      dismissDirection: DismissDirection.horizontal,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      backgroundColor: kAccentDarkBlue,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      duration: duration,
      action: (actionLabel != null && onAction != null)
          ? SnackBarAction(
              label: actionLabel,
              textColor: const Color(0xFFB9D7FF),
              onPressed: onAction,
            )
          : null,
      content: Row(children: [
        Icon(icon, color: Colors.white, size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      ]),
    ),
  );
}

/// Floating action button lifted above the floating glass bottom-nav pill.
class GlassFab extends StatelessWidget {
  final VoidCallback onPressed;
  final IconData icon;
  final String? label;

  const GlassFab(
      {super.key, required this.onPressed, required this.icon, this.label});

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppMotion.reduceMotion(context);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(18));
    final Widget fab = label == null
        ? FloatingActionButton(
            heroTag: null,
            backgroundColor: context.cAccent,
            elevation: 3,
            shape: const CircleBorder(),
            onPressed: onPressed,
            child: Icon(icon, color: Colors.white),
          )
        : FloatingActionButton.extended(
            heroTag: null,
            backgroundColor: context.cAccent,
            elevation: 3,
            shape: shape,
            onPressed: onPressed,
            icon: Icon(icon, color: Colors.white),
            label: Text(label!,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700)),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 92),
      child: AnimatedScale(
        scale: 1,
        duration: reduceMotion ? Duration.zero : AppMotion.micro,
        child: fab,
      ),
    );
  }
}
