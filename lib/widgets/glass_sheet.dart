import 'package:flutter/material.dart';

import '../theme/adaptive.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import 'glass_card.dart';
import 'glass_sheet_route.dart';

/// Frosted-glass modal bottom sheet used for context menus and forms.
///
/// Keyboard-aware: the sheet lifts above the on-screen keyboard and never
/// grows past the space left above it. Set [scrollable] for taller form
/// content so its fields stay reachable while typing.
class GlassSheet extends StatelessWidget {
  final List<Widget> children;
  final String? title;
  final Widget? header;

  /// Enables scrolling when the body is taller than the available space.
  /// Leave false for short action lists so whole-sheet drag dismissal works.
  final bool scrollable;

  const GlassSheet({
    super.key,
    required this.children,
    this.title,
    this.header,
    this.scrollable = false,
  });

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final reduceMotion = AppMotion.reduceMotion(context);
    // Keep the card inside the visible area above the keyboard.
    final maxCardHeight = (mq.size.height - mq.padding.top - mq.viewInsets.bottom - 24)
        .clamp(160.0, mq.size.height);

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Grabber (sheets.md: provide a grabber when resizable/drag-dismissable).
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
    );

    return AnimatedPadding(
      duration: reduceMotion ? Duration.zero : AppMotion.standard,
      curve: AppMotion.enter,
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: 24 + mq.viewInsets.bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxCardHeight),
        child: GlassCard(
          radius: 24,
          opacity: 0.85,
          blur: 24,
          child: SingleChildScrollView(
            // Inert while the content fits, so drag-to-dismiss still works.
            physics: scrollable
                ? const ClampingScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            child: body,
          ),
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
    // Sheet card paints a background; ListTile needs its own Material to keep
    // splash/background behavior valid.
    return Material(
      color: Colors.transparent,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        minVerticalPadding: 10,
        leading: Icon(icon, color: resolved),
        title: Text(label,
            style: TextStyle(color: resolved, fontWeight: FontWeight.w600)),
        onTap: () {
          // Dismiss sheet first, then run action.
          final navigator = Navigator.of(context);
          navigator.maybePop();
          onTap();
        },
      ),
    );
  }
}

/// Convenience wrapper for the reusable glass sheet route (spring in/out, drag dismiss).
Future<T?> showGlassSheet<T>(
  BuildContext context, {
  String? title,
  Widget? header,
  required List<Widget> children,
  bool scrollable = false,
}) {
  return showGlassSheetRoute<T>(
    context,
    builder: (_) => GlassSheet(
      title: title,
      header: header,
      scrollable: scrollable,
      children: children,
    ),
  );
}

/// Shows a centered frosted-glass modal. Use for richer forms that read better
/// in a focused, centered card than in a bottom sheet.
Future<T?> showCenteredGlassDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.black.o(0.42),
    builder: (ctx) => CenteredGlassDialog(child: builder(ctx)),
  );
}

/// Centered glass card that sizes itself to the viewport and lifts above the
/// keyboard. Give it a bounded child (e.g. a Column with an [Expanded] list).
class CenteredGlassDialog extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const CenteredGlassDialog({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 16, 18, 16),
  });

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final available = mq.size.height - mq.viewInsets.bottom;
    final maxHeight = (available * 0.82).clamp(240.0, 900.0);
    return AnimatedPadding(
      duration: AppMotion.reduceMotion(context) ? Duration.zero : AppMotion.standard,
      curve: AppMotion.enter,
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: mq.viewInsets.bottom,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 440, maxHeight: maxHeight),
          // showDialog has no Material ancestor of its own, so TextField,
          // IconButton and other ink widgets inside the card would throw
          // "No Material widget found". Provide one here.
          child: Material(
            type: MaterialType.transparency,
            child: GlassCard(
              radius: 26,
              opacity: 0.95,
              blur: 26,
              padding: padding,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Header row used at the top of a centered dialog: leading icon, title and a
/// close button. Keeps the two group modals visually identical.
class DialogHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onClose;

  const DialogHeader({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: context.cAccent.o(0.14),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: context.cAccent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: context.cTxt)),
                if (subtitle != null)
                  Text(subtitle!,
                      style: TextStyle(fontSize: 11.5, color: context.cSoft)),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close_rounded, color: context.cSoft),
            tooltip: 'Close',
            onPressed: onClose ?? () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}
