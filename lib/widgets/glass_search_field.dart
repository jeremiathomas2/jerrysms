import 'package:flutter/material.dart';

import '../theme/adaptive.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import 'glass_card.dart';

class GlassSearchField extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  const GlassSearchField(
      {super.key, required this.hint, required this.onChanged, this.controller});

  @override
  State<GlassSearchField> createState() => _GlassSearchFieldState();
}

class _GlassSearchFieldState extends State<GlassSearchField> {
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (!mounted) return;
      setState(() => _focused = _focusNode.hasFocus);
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppMotion.reduceMotion(context);
    final accent = context.cAccent;
    return AnimatedContainer(
      duration: reduceMotion ? Duration.zero : AppMotion.micro,
      curve: AppMotion.enter,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _focused ? accent.o(0.45) : Colors.transparent,
          width: 1.2,
        ),
      ),
      child: GlassCard(
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        opacity: _focused ? 0.72 : 0.55,
        blur: 0,
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              Icon(Icons.search_rounded, color: _focused ? accent : context.cTxt, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  focusNode: _focusNode,
                  controller: widget.controller,
                  onChanged: widget.onChanged,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: widget.hint,
                    hintStyle: TextStyle(color: context.cFaint, fontSize: 14),
                    isCollapsed: true,
                  ),
                  style: TextStyle(fontSize: 14, color: context.cTxt),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FilterChipsRow extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelect;
  const FilterChipsRow(
      {super.key,
      required this.options,
      required this.selected,
      required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppMotion.reduceMotion(context);
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final opt = options[i];
          final isSel = opt == selected;
          final bg = isSel ? context.cAccent : context.cSurface.o(context.isDark ? 0.35 : 0.55);
          final border = isSel ? context.cAccent : (context.isDark ? Colors.white.o(0.12) : Colors.white.o(0.8));
          return Semantics(
            button: true,
            selected: isSel,
            label: opt,
            child: GestureDetector(
              onTap: () => onSelect(opt),
              child: AnimatedContainer(
                duration: reduceMotion ? Duration.zero : AppMotion.micro,
                curve: AppMotion.enter,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                alignment: Alignment.center,
                child: AnimatedDefaultTextStyle(
                  duration: reduceMotion ? Duration.zero : AppMotion.micro,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: isSel ? Colors.white : context.cTxt,
                  ),
                  child: Text(opt),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
