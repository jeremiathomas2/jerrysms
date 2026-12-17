import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../models/contact.dart';
import '../../services/app_data.dart';
import '../../services/sms_platform_bridge.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_search_field.dart';
import '../../widgets/glass_sheet.dart';
import '../../widgets/section_label.dart';
import '../messages/conversation_screen.dart';
import 'contact_detail_screen.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  final AppData data = AppData.instance;
  String query = '';
  bool onlyFavorites = false;

  int _cachedRev = -1;
  String _cachedQuery = '';
  bool _cachedOnlyFav = false;
  List<ContactModel> _cachedList = const <ContactModel>[];

  @override
  void initState() {
    super.initState();
    data.syncDeviceContacts();
  }

  Future<void> _resync() => data.syncDeviceContacts(force: true);

  List<ContactModel> _visibleContacts(int rev) {
    if (rev == _cachedRev &&
        query == _cachedQuery &&
        onlyFavorites == _cachedOnlyFav) {
      return _cachedList;
    }
    var list = data.contacts
        .where((c) =>
            c.name.toLowerCase().contains(query.toLowerCase()) ||
            c.phone.contains(query))
        .toList();
    if (onlyFavorites) list = list.where((c) => c.favorite).toList();
    list.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    _cachedRev = rev;
    _cachedQuery = query;
    _cachedOnlyFav = onlyFavorites;
    _cachedList = list;
    return list;
  }

  void _openConversationFor(ContactModel c) async {
    final convo = data.ensureConversation(c.name,
        phone: c.phone, saved: c.saved);
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => ConversationScreen(conversationId: convo.id)));
    if (mounted) setState(() {});
  }

  void _showAddContact() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    showGlassSheet(
      context,
      title: 'New Contact',
      scrollable: true,
      children: [
        TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: 'Full name')),
        const SizedBox(height: 10),
        TextField(
            controller: phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration:
                const InputDecoration(labelText: 'Phone number')),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: context.cAccent,
                  foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty ||
                  phoneCtrl.text.trim().isEmpty) {
                return;
              }
              data.upsertContact(ContactModel(
                id: 'ct${DateTime.now().microsecondsSinceEpoch}',
                name: nameCtrl.text.trim(),
                phone: phoneCtrl.text.trim(),
                avatarColor: kAccentDarkBlueSoft,
              ));
              Navigator.of(context).maybePop();
            },
            child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Save Contact')),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text('Contacts',
            style: TextStyle(
                fontWeight: FontWeight.w800, color: context.cTxt)),
        actions: [
          IconButton(
            icon: Icon(onlyFavorites
                ? Icons.star_rounded
                : Icons.star_outline_rounded,
                color: context.cTxt),
            onPressed: () => setState(() => onlyFavorites = !onlyFavorites),
          ),
        ],
      ),
      floatingActionButton: GlassFab(
        onPressed: _showAddContact,
        icon: Icons.person_add_rounded,
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: data.revision,
        builder: (context, rev, _) {
          final detection = data.whatsAppDetectionEnabled;
          final list = _visibleContacts(rev);
          final itemCount = 2 + (list.isEmpty ? 1 : list.length);

          return RefreshIndicator(
            color: context.cTxt,
            onRefresh: _resync,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
              itemCount: itemCount,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return GlassSearchField(
                      hint: 'Search contacts or numbers…',
                      onChanged: (v) => setState(() => query = v));
                }
                if (index == 1) {
                  return const SectionLabel('All Contacts',
                      icon: Icons.contacts_rounded);
                }
                if (list.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 60),
                    child: Column(children: [
                      Icon(Icons.contacts_outlined,
                          size: 44, color: context.cAccent.o(0.35)),
                      const SizedBox(height: 12),
                      Text(
                        query.isEmpty
                            ? 'No contacts yet.\nPull down to import from your phone.'
                            : 'No contacts match this search.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: context.cFaint,
                            fontSize: 13.5,
                            height: 1.5),
                      ),
                    ]),
                  );
                }

                final c = list[index - 2];
                final wa = SmsPlatformBridge.whatsAppAvailability(c.phone,
                    detectionEnabled: detection);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                ContactDetailScreen(contactId: c.id))),
                    child: Row(
                      children: [
                        avatarFor(c.name, c.avatarColor, saved: c.saved),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Flexible(
                                  child: Text(c.name,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: context.cTxt,
                                          fontSize: 15)),
                                ),
                                if (c.favorite)
                                  const Padding(
                                      padding: EdgeInsets.only(left: 5),
                                      child: Icon(Icons.star_rounded,
                                          size: 14, color: kPendingAmber)),
                              ]),
                              Text(c.phone,
                                  style: TextStyle(
                                      fontSize: 12.5, color: context.cFaint)),
                            ],
                          ),
                        ),
                        if (wa != null)
                          Icon(Icons.circle,
                              size: 8,
                              color: wa ? kSuccessGreen : context.cFaint),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(Icons.sms_rounded,
                              color: context.cTxt, size: 20),
                          onPressed: () => _openConversationFor(c),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
