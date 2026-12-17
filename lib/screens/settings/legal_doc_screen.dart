import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';
import '../../widgets/glass_card.dart';

/// Simple scrollable legal document (Privacy Policy / Terms of Service).
class LegalDocScreen extends StatelessWidget {
  final String title;
  final List<LegalSection> sections;

  const LegalDocScreen({
    super.key,
    required this.title,
    required this.sections,
  });

  factory LegalDocScreen.privacyPolicy() => const LegalDocScreen(
        title: 'Privacy Policy',
        sections: [
          LegalSection(
            'Information we handle',
            'JerrySMS processes the SMS messages, contacts and groups you '
                'create or receive so it can display your conversations, send '
                'messages and run bulk campaigns. Message content stays on your '
                'device in the app database.',
          ),
          LegalSection(
            'On-device storage',
            'Conversations, contacts, groups, campaigns and your settings are '
                'stored locally using the device database. Backups you create '
                'are written as JSON files in the app documents folder and are '
                'never uploaded automatically.',
          ),
          LegalSection(
            'Permissions',
            'SMS and phone permissions are required to send messages and read '
                'your SIM information. Contacts access is used only to import '
                'your address book into the app. Notification permission is used '
                'for message alerts. You can revoke any permission in the '
                'system settings.',
          ),
          LegalSection(
            'What we do not do',
            'JerrySMS does not sell your data and does not read your messages '
                'for advertising. No message content leaves your device except '
                'through the SMS network when you press send.',
          ),
          LegalSection(
            'Your controls',
            'You can delete conversations, clear blocked numbers, disable '
                'notifications, turn on app lock, and export or restore backups '
                'at any time from Settings.',
          ),
        ],
      );

  factory LegalDocScreen.termsOfService() => const LegalDocScreen(
        title: 'Terms of Service',
        sections: [
          LegalSection(
            'Acceptable use',
            'You agree to use JerrySMS only to send messages you are authorised '
                'to send. Bulk messaging features must be used in line with your '
                'carrier rules and all applicable anti-spam and consent laws.',
          ),
          LegalSection(
            'Your responsibility',
            'You are responsible for the content of the messages you send and '
                'for holding valid consent from the recipients of bulk '
                'campaigns. Standard carrier messaging rates apply.',
          ),
          LegalSection(
            'Service availability',
            'Message sending depends on your carrier, SIM and network coverage. '
                'Delivery reports and scheduled messages are best-effort and may '
                'be delayed or unavailable on some networks.',
          ),
          LegalSection(
            'Data and backups',
            'You are responsible for creating and keeping your own backups. '
                'Clearing app data or uninstalling the app removes local data '
                'that has not been backed up.',
          ),
          LegalSection(
            'Changes',
            'These terms may be updated as the app evolves. Continued use of '
                'JerrySMS after an update means you accept the revised terms.',
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(title,
            style: TextStyle(
                fontWeight: FontWeight.w800, color: context.cTxt)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          for (final section in sections)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassCard(
                radius: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(section.heading,
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: context.cTxt)),
                    const SizedBox(height: 6),
                    Text(section.body,
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: context.cSoft)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class LegalSection {
  final String heading;
  final String body;
  const LegalSection(this.heading, this.body);
}
