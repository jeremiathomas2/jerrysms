import 'package:flutter/material.dart';

import '../theme/adaptive.dart';
import '../theme/app_colors.dart';
import 'glass_card.dart';

class GlassSearchField extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  const GlassSearchField(
      {super.key, required this.hint, required this.onChanged, this.controller});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      opacity: 0.55,
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            Icon(Icons.search_rounded, color: context.cTxt, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: hint,
                  hintStyle: TextStyle(color: context.cFaint, fontSize: 14),
                  isCollapsed: true,
                ),
                style: TextStyle(fontSize: 14, color: context.cTxt),
              ),
            ),
          ],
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
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final opt = options[i];
          final isSel = opt == selected;
          return GestureDetector(
            onTap: () => onSelect(opt),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isSel ? kAccentDarkBlue : Colors.white.o(0.55),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: isSel ? kAccentDarkBlue : Colors.white.o(0.8)),
              ),
              alignment: Alignment.center,
              child: Text(
                opt,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: isSel
                      ? Colors.white
                      : (context.isDark ? kTextDark : kAccentDarkBlue),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
