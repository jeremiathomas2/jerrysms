import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../models/contact.dart';
import '../../services/app_data.dart';
import '../../services/sms_platform_bridge.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_search_field.dart';
import '../../widgets/section_label.dart';

class PickContactScreen extends StatefulWidget {
  const PickContactScreen({super.key});

  @override
  State<PickContactScreen> createState() => _PickContactScreenState();
}

class _PickContactScreenState extends State<PickContactScreen> {
  final AppData data = AppData.instance;
  String query = '';
  final _numCtrl = TextEditingController();

  @override
  void dispose() {
    _numCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detection = data.whatsAppDetectionEnabled;
    final list = data.contacts
        .where((c) =>
            c.name.toLowerCase().contains(query.toLowerCase()) ||
            c.phone.contains(query))
        .toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
          title: Text('New Message',
              style:
                  TextStyle(color: context.cTxt, fontWeight: FontWeight.w800))),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: 4 + list.length,
        itemBuilder: (context, index) {
          if (index == 0) {
            return GlassSearchField(
                hint: 'Search contacts',
                onChanged: (v) => setState(() => query = v));
          }
          if (index == 1) {
            return const SizedBox(height: 12);
          }
          if (index == 2) {
            return GlassCard(
              child: Row(children: [
                Icon(Icons.dialpad_rounded, color: context.cTxt),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _numCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                        hintText: 'Enter phone number',
                        border: InputBorder.none,
                        isCollapsed: true),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    if (_numCtrl.text.trim().isEmpty) return;
                    Navigator.pop(
                      context,
                      ContactModel(
                          id: 'adhoc',
                          name: _numCtrl.text.trim(),
                          phone: _numCtrl.text.trim(),
                          saved: false,
                          avatarColor: kAccentDarkBlueSoft),
                    );
                  },
                  child: Text('Start'),
                ),
              ]),
            );
          }
          if (index == 3) {
            return const SectionLabel('Contacts', icon: Icons.contacts_rounded);
          }

          final c = list[index - 4];
          final wa = SmsPlatformBridge.whatsAppAvailability(c.phone,
              detectionEnabled: detection);
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              onTap: () => Navigator.pop(context, c),
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(children: [
                avatarFor(c.name, c.avatarColor, radius: 18, saved: c.saved),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.name,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: context.cTxt)),
                        Text(c.phone,
                            style: TextStyle(
                                fontSize: 12, color: context.cFaint)),
                      ]),
                ),
                if (wa == true)
                  Icon(Icons.chat_rounded, size: 16, color: kSuccessGreen),
              ]),
            ),
          );
        },
      ),
    );
  }
}
