import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

/// A reusable glass bottom-sheet route with spring present/dismiss,
/// drag-to-dismiss with velocity, and a scrim that fades with drag progress.
/// Keeps sheet content/actions identical; this only changes presentation.
Future<T?> showGlassSheetRoute<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return Navigator.of(context).push<T>(_GlassSheetRoute<T>(
    builder: builder,
    barrierDismissible: barrierDismissible,
  ));
}

class _GlassSheetRoute<T> extends PopupRoute<T> {
  final WidgetBuilder builder;
  @override
  final bool barrierDismissible;

  _GlassSheetRoute({required this.builder, this.barrierDismissible = true});

  @override
  Duration get transitionDuration => AppMotion.large;

  @override
  Duration get reverseTransitionDuration => AppMotion.standard;

  @override
  Color? get barrierColor => null; // we paint our own animated scrim

  @override
  String? get barrierLabel => 'Dismiss';

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation) {
    return _DraggableSheetFrame(builder: builder);
  }

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    final reduce = AppMotion.reduceMotion(context);
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    );
    final scrimOpacity = Tween<double>(begin: 0, end: 0.28).animate(curved);
    final slide = reduce
        ? const AlwaysStoppedAnimation(Offset.zero)
        : Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
            .animate(curved);
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        return Stack(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: barrierDismissible ? () => Navigator.of(context).maybePop() : null,
              child: FadeTransition(
                opacity: scrimOpacity,
                child: Container(color: Colors.black),
              ),
            ),
            FadeTransition(
              opacity: curved,
              child: SlideTransition(position: slide, child: child),
            ),
          ],
        );
      },
    );
  }
}

class _DraggableSheetFrame extends StatefulWidget {
  final WidgetBuilder builder;
  const _DraggableSheetFrame({required this.builder});

  @override
  State<_DraggableSheetFrame> createState() => _DraggableSheetFrameState();
}

class _DraggableSheetFrameState extends State<_DraggableSheetFrame>
    with SingleTickerProviderStateMixin {
  double _dragOffset = 0;
  late final AnimationController _resetController;

  @override
  void initState() {
    super.initState();
    // Must be created here (while the element is active). A lazy `late final`
    // initializer would first run inside dispose() when the sheet is dismissed
    // without a drag, and the AnimationController's TickerMode lookup would
    // then hit a deactivated ancestor.
    _resetController = AnimationController(
      vsync: this,
      duration: AppMotion.standard,
    );
  }

  @override
  void dispose() {
    _resetController.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragOffset = (_dragOffset + details.delta.dy).clamp(0.0, 400.0);
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final shouldDismiss = _dragOffset > 90 || velocity > 700;
    if (shouldDismiss) {
      Navigator.of(context).maybePop();
      return;
    }
    // Spring back.
    final start = _dragOffset;
    _resetController.stop();
    _resetController.value = 0;
    final anim = Tween<double>(begin: start, end: 0).animate(
      CurvedAnimation(parent: _resetController, curve: Curves.easeOutCubic),
    );
    void listener() {
      setState(() => _dragOffset = anim.value);
    }
    anim.addListener(listener);
    _resetController.forward().whenComplete(() {
      anim.removeListener(listener);
      if (mounted) setState(() => _dragOffset = 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final dismissProgress = (_dragOffset / 260).clamp(0.0, 1.0);
    // Keyboard offset and height clamping are handled by [GlassSheet], so it
    // can react to inset changes even when hosted in a plain modal sheet.
    return Align(
      alignment: Alignment.bottomCenter,
      child: Transform.translate(
        offset: Offset(0, _dragOffset),
        child: Opacity(
          opacity: 1 - (dismissProgress * 0.25),
          child: GestureDetector(
            onVerticalDragUpdate: _onDragUpdate,
            onVerticalDragEnd: _onDragEnd,
            child: SafeArea(
              top: false,
              child: Material(
                type: MaterialType.transparency,
                child: widget.builder(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
