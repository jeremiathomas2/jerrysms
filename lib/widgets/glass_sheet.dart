import 'package:flutter/material.dart';

import '../theme/adaptive.dart';
import '../theme/app_colors.dart';
import 'glass_card.dart';

/// Frosted-glass modal bottom sheet used for context menus and forms.
class GlassSheet extends StatelessWidget {
  final List<Widget> children;
  final String? title;
  final Widget? header;

  const GlassSheet({super.key, required this.children, this.title, this.header});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: 24 + MediaQuery.of(context).viewInsets.bottom * 0,
      ),
      child: GlassCard(
        radius: 24,
        opacity: 0.85,
        blur: 24,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: context.cFaint.o(0.6),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            if (title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(title!,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: context.cTxt,
                        fontSize: 15)),
              ),
            ?header,
            ...children,
          ],
        ),
      ),
    );
  }
}

class GlassSheetAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const GlassSheetAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? context.cTxt;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: resolved),
      title: Text(label,
          style: TextStyle(color: resolved, fontWeight: FontWeight.w600)),
      onTap: () {
        onTap();
        if (context.mounted) Navigator.of(context).maybePop();
      },
    );
  }
}

/// Convenience wrapper matching the reference `showModalBottomSheet` style.
Future<T?> showGlassSheet<T>(
  BuildContext context, {
  String? title,
  Widget? header,
  required List<Widget> children,
  bool isScrollControlled = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: isScrollControlled,
    builder: (_) => GlassSheet(title: title, header: header, children: children),
  );
}
