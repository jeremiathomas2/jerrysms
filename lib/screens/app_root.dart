import 'package:flutter/material.dart';

import '../theme/adaptive.dart';
import '../theme/app_colors.dart';
import '../widgets/glass_card.dart';
import 'bulk/bulk_sms_screen.dart';
import 'contacts/contacts_screen.dart';
import 'groups/groups_screen.dart';
import 'messages/messages_screen.dart';
import 'settings/settings_screen.dart';

class _TabSpec {
  final IconData icon;
  final String label;
  const _TabSpec({required this.icon, required this.label});
}

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  int _index = 0;

  static const List<_TabSpec> _tabs = [
    _TabSpec(icon: Icons.chat_bubble_rounded, label: 'Messages'),
    _TabSpec(icon: Icons.contacts_rounded, label: 'Contacts'),
    _TabSpec(icon: Icons.groups_rounded, label: 'Groups'),
    _TabSpec(icon: Icons.campaign_rounded, label: 'Bulk SMS'),
    _TabSpec(icon: Icons.settings_rounded, label: 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    // The global glass gradient comes from MaterialApp.builder; the shell
    // itself only needs a transparent scaffold on top of it.
    return Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _index,
            children: const [
              MessagesScreen(),
              ContactsScreen(),
              GroupsScreen(),
              BulkSmsScreen(),
              SettingsScreen(),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: GlassCard(
              radius: 26,
              opacity: 0.65,
              padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(_tabs.length, (i) {
                  final selected = i == _index;
                  final tab = _tabs[i];
                  final accent = context.isDark ? kAccentBright : kAccentDarkBlue;
                  final idle = context.isDark ? kTextFaintDark : Colors.black45;
                  return Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => setState(() => _index = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: selected
                              ? accent.o(0.12)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(tab.icon,
                                size: 22,
                                color: selected ? accent : idle),
                            const SizedBox(height: 3),
                            Text(
                              tab.label,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected ? accent : idle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
    );
  }
}
