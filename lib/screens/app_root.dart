import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_data.dart';
import '../theme/adaptive.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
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

  static const List<Widget> _screens = [
    MessagesScreen(),
    ContactsScreen(),
    GroupsScreen(),
    BulkSmsScreen(),
    SettingsScreen(),
  ];

  void _selectTab(int i) {
    if (i == _index) return;
    HapticFeedback.selectionClick();
    setState(() => _index = i);
  }

  Widget _unreadBadge(int unread, bool reduceMotion) {
    if (unread <= 0) return const SizedBox.shrink();
    final label = unread > 99 ? '99+' : '$unread';
    return AnimatedSwitcher(
      duration: reduceMotion ? Duration.zero : AppMotion.micro,
      transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
      child: Container(
        key: ValueKey(label),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        constraints: const BoxConstraints(minWidth: 18, minHeight: 16),
        decoration: BoxDecoration(
          color: kFailRed,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // No whole-shell listening to AppData: only the unread badge listens.
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: _TabBody(index: _index, children: _screens),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: GlassCard(
            radius: 26,
            blur: 20,
            opacity: 0.72,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final tabWidth = constraints.maxWidth / _tabs.length;
                final accent = context.isDark ? kAccentBright : kAccentDarkBlue;
                final idle = context.isDark ? kTextFaintDark : Colors.black45;
                final reduceMotion = AppMotion.reduceMotion(context);
                // Grow the bar with the (clamped) text scale so labels never
                // clip, but stay a comfortable tap target on every phone.
                final scale = MediaQuery.textScalerOf(context).scale(1);
                final navHeight = (56 * scale).clamp(56.0, 74.0);
                return SizedBox(
                  height: navHeight,
                  child: Stack(
                    children: [
                      AnimatedPositioned(
                        duration: reduceMotion ? Duration.zero : AppMotion.standard,
                        curve: Curves.easeOutCubic,
                        left: tabWidth * _index + 3,
                        top: 2,
                        bottom: 2,
                        width: tabWidth - 6,
                        child: Container(
                          decoration: BoxDecoration(
                            color: accent.o(0.12),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: accent.o(0.10)),
                          ),
                        ),
                      ),
                      Row(
                        children: List.generate(_tabs.length, (i) {
                          final selected = i == _index;
                          final tab = _tabs[i];
                          return Expanded(
                            child: Semantics(
                              selected: selected,
                              button: true,
                              label: tab.label,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () => _selectTab(i),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          AnimatedScale(
                                            scale: selected ? 1.0 : 0.94,
                                            duration: reduceMotion ? Duration.zero : AppMotion.micro,
                                            curve: AppMotion.enter,
                                            child: Icon(
                                              tab.icon,
                                              size: 22,
                                              color: selected ? accent : idle,
                                            ),
                                          ),
                                          if (i == 0)
                                            Positioned(
                                              right: -10,
                                              top: -6,
                                              child: ValueListenableBuilder<int>(
                                                valueListenable: AppData.instance.unreadCount,
                                                builder: (context, unread, _) =>
                                                    _unreadBadge(unread, reduceMotion),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      AnimatedDefaultTextStyle(
                                        duration: reduceMotion ? Duration.zero : AppMotion.micro,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                          color: selected ? accent : idle,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(tab.label, maxLines: 1),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Preserves state (IndexedStack) and adds a subtle fade-through between tabs.
class _TabBody extends StatelessWidget {
  final int index;
  final List<Widget> children;
  const _TabBody({required this.index, required this.children});

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppMotion.reduceMotion(context);
    return IndexedStack(
      index: index,
      children: List.generate(children.length, (i) {
        final active = i == index;
        return IgnorePointer(
          ignoring: !active,
          child: AnimatedOpacity(
            duration: reduceMotion ? Duration.zero : AppMotion.standard,
            curve: AppMotion.enter,
            opacity: active ? 1 : 0,
            child: children[i],
          ),
        );
      }),
    );
  }
}
