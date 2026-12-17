import 'package:flutter/material.dart';

import '../models/contact.dart';
import '../theme/adaptive.dart';
import '../theme/app_motion.dart';
import 'common_widgets.dart';
import 'glass_card.dart';
import 'glass_search_field.dart';

/// Searchable, scrollable contact list meant to be placed inside a centered
/// dialog. Renders a search field plus a flexible list; the parent decides what
/// a tap does (add / toggle selection) via [onTapContact].
class ContactSearchPicker extends StatefulWidget {
  final List<ContactModel> contacts;
  final ValueChanged<ContactModel> onTapContact;
  final Set<String> selectedIds;
  final String hint;
  final String emptyLabel;

  /// Optional trailing status text per contact (e.g. 'Already added').
  final String? Function(ContactModel)? badgeFor;

  const ContactSearchPicker({
    super.key,
    required this.contacts,
    required this.onTapContact,
    this.selectedIds = const <String>{},
    this.hint = 'Search contacts…',
    this.emptyLabel = 'No contacts match your search',
    this.badgeFor,
  });

  @override
  State<ContactSearchPicker> createState() => _ContactSearchPickerState();
}

class _ContactSearchPickerState extends State<ContactSearchPicker> {
  final _ctrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final list = q.isEmpty
        ? widget.contacts
        : widget.contacts
            .where((c) =>
                c.name.toLowerCase().contains(q) || c.phone.contains(q))
            .toList();

    return Column(
      children: [
        GlassSearchField(
          hint: widget.hint,
          controller: _ctrl,
          onChanged: (v) => setState(() => _q = v),
        ),
        const SizedBox(height: 8),
        Flexible(
          child: list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.search_off_rounded,
                          color: context.cFaint, size: 34),
                      const SizedBox(height: 8),
                      Text(widget.emptyLabel,
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: context.cSoft, fontSize: 12.5)),
                    ],
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final c = list[i];
                    final selected = widget.selectedIds.contains(c.id);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: GlassCard(
                        blur: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        opacity: selected ? 0.72 : 0.5,
                        onTap: () => widget.onTapContact(c),
                        child: Row(
                          children: [
                            avatarFor(c.name, c.avatarColor,
                                radius: 16, saved: c.saved),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(c.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                          color: context.cTxt)),
                                  Text(c.phone,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          color: context.cFaint)),
                                ],
                              ),
                            ),
                            if (widget.badgeFor?.call(c) != null)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Text(widget.badgeFor!(c)!,
                                    style: TextStyle(
                                        fontSize: 10.5,
                                        color: context.cSoft,
                                        fontWeight: FontWeight.w600)),
                              ),
                            _CheckDot(selected: selected),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _CheckDot extends StatelessWidget {
  final bool selected;
  const _CheckDot({required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.reduceMotion(context)
          ? Duration.zero
          : AppMotion.micro,
      curve: AppMotion.enter,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: selected ? context.cAccent : Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(
            color: selected ? context.cAccent : context.cFaint, width: 1.4),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
          : null,
    );
  }
}
