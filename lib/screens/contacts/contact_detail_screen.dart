import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../models/contact.dart';
import '../../models/group.dart';
import '../../services/app_data.dart';
import '../../services/sms_platform_bridge.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_sheet.dart';
import '../../widgets/section_label.dart';
import '../messages/conversation_screen.dart';

class ContactDetailScreen extends StatefulWidget {
  final String contactId;
  const ContactDetailScreen({super.key, required this.contactId});

  @override
  State<ContactDetailScreen> createState() => _ContactDetailScreenState();
}

class _ContactDetailScreenState extends State<ContactDetailScreen> {
  final AppData data = AppData.instance;
  late ContactModel contact;

  @override
  void initState() {
    super.initState();
    contact = data.contacts.firstWhere((c) => c.id == widget.contactId);
  }

  void _openSms() async {
    final convo = data.ensureConversation(contact.name,
        phone: contact.phone, saved: contact.saved);
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => ConversationScreen(conversationId: convo.id)));
    if (mounted) setState(() {});
  }

  void _pickGroup() {
    showGlassSheet(
      context,
      title: 'Add to group',
      children: data.groups
          .map((g) => GlassSheetAction(
                icon: Icons.groups_rounded,
                label: g.name,
                onTap: () {
                  g.members.add(GroupMemberModel(
                      id: 'gm${DateTime.now().microsecondsSinceEpoch}',
                      name: contact.name,
                      phone: contact.phone,
                      saved: contact.saved));
                  data.upsertGroup(g);
                  showGlassSnack(context, 'Added to ${g.name}');
                },
              ))
          .toList(),
    );
  }

  Widget _actionButton(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
         CircleAvatar(
             radius: 24,
             backgroundColor: context.cAccent.o(0.12),
             child: Icon(icon, color: context.cTxt)),
        const SizedBox(height: 6),
        Text(label,
            style: TextStyle(
                fontSize: 11.5,
                color: context.cTxt,
                fontWeight: FontWeight.w600)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text('Contact',
            style:
                TextStyle(color: context.cTxt, fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            icon: Icon(
                contact.favorite
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: kPendingAmber),
            onPressed: () {
              contact.favorite = !contact.favorite;
              data.upsertContact(contact);
              setState(() {});
            },
          ),
        ],
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: data.revision,
        builder: (context, _, _) {
          final stillExists =
              data.contacts.any((c) => c.id == widget.contactId);
          if (!stillExists) {
            final navigator = Navigator.of(context);
            Future.microtask(() {
              if (mounted && navigator.canPop()) navigator.pop();
            });
            return const SizedBox.shrink();
          }
          final detection = data.whatsAppDetectionEnabled;
          final wa = SmsPlatformBridge.whatsAppAvailability(contact.phone,
              detectionEnabled: detection);

          Widget buildItem(int index) {
            switch (index) {
              case 0:
                return Center(
                  child: Column(children: [
                    avatarFor(contact.name, contact.avatarColor, radius: 44),
                    const SizedBox(height: 10),
                    Text(contact.name,
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: context.cTxt)),
                    Text(contact.phone,
                        style: TextStyle(color: context.cSoft)),
                    const SizedBox(height: 4),
                    if (wa != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                            color:
                                (wa ? kSuccessGreen : context.cFaint).o(0.16),
                            borderRadius: BorderRadius.circular(20)),
                        child: Text(
                            wa
                                ? 'WhatsApp available'
                                : 'WhatsApp unavailable',
                            style: TextStyle(
                                fontSize: 11,
                                color: wa ? kSuccessGreen : context.cSoft)),
                      )
                    else
                      Text('WhatsApp status: Unknown',
                          style:
                              TextStyle(fontSize: 11, color: context.cFaint)),
                  ]),
                );
              case 1:
                return const SizedBox(height: 20);
              case 2:
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _actionButton(Icons.sms_rounded, 'SMS', _openSms),
                    _actionButton(Icons.call_rounded, 'Call', () {
                      showGlassSnack(context, 'Calling ${contact.phone}…',
                          icon: Icons.call_rounded);
                    }),
                    if (wa == true)
                      _actionButton(Icons.chat_rounded, 'WhatsApp', () {
                        showGlassSnack(context, 'Opening WhatsApp…',
                            icon: Icons.chat_rounded);
                      }),
                    _actionButton(
                        Icons.group_add_rounded, 'To Group', _pickGroup),
                  ],
                );
              case 3:
                return const SectionLabel('Details',
                    icon: Icons.info_outline_rounded);
              case 4:
                return GlassCard(
                  child: Column(children: [
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading:
                            Icon(Icons.phone_rounded, color: context.cTxt),
                        title: Text(contact.phone),
                        subtitle: Text('Mobile')),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading:
                          Icon(Icons.badge_rounded, color: context.cTxt),
                      title: Text(contact.saved
                          ? 'Saved contact'
                          : 'Unsaved number'),
                    ),
                  ]),
                );
              case 5:
                return const SizedBox(height: 14);
              case 6:
              default:
                return OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: kFailRed,
                      side: const BorderSide(color: kFailRed)),
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    await data.deleteContact(contact.id);
                    if (mounted && navigator.canPop()) navigator.pop();
                  },
                  icon: Icon(Icons.delete_outline_rounded),
                  label: Text('Delete Contact'),
                );
            }
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
            itemCount: 7,
            itemBuilder: (context, index) => buildItem(index),
          );
        },
      ),
    );
  }
}
