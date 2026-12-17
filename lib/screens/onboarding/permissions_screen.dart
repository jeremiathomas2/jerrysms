import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../services/app_data.dart';
import '../../services/permission_service.dart';
import '../../theme/app_colors.dart';
import '../app_root.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  bool _sms = false;
  bool _contacts = false;
  bool _notifications = false;
  bool _busy = false;

  Future<void> _checkCurrent() async {
    final sms = await PermissionService.hasSms;
    final contacts = await PermissionService.hasContacts;
    final notifications = await PermissionService.hasNotifications;
    if (!mounted) return;
    setState(() {
      _sms = sms;
      _contacts = contacts;
      _notifications = notifications;
    });
  }

  @override
  void initState() {
    super.initState();
    _checkCurrent();
  }

  Future<void> _request(int which) async {
    if (_busy) return;
    setState(() => _busy = true);
    switch (which) {
      case 0:
        await PermissionService.requestSmsPermissions();
      case 1:
        await PermissionService.requestContactsPermission();
      case 2:
        await PermissionService.requestNotificationsPermission();
    }
    await _checkCurrent();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: context.isDark ? const [kBgTopDark, kBgBottomDark] : const [kBgTop, kBgBottom],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(Icons.arrow_back_rounded,
                      color: context.cTxt),
                ),
                const SizedBox(height: 4),
                Text('Permissions',
                    style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: context.cTxt)),
                const SizedBox(height: 8),
                Text(
                  'JerrySMS needs these to send SMS, read your contacts and '
                  'alert you about deliveries. You can also continue without them.',
                  style: TextStyle(
                      fontSize: 13.5, height: 1.5, color: context.cSoft),
                ),
                const SizedBox(height: 22),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _permCard(
                          icon: Icons.sms_outlined,
                          title: 'SMS',
                          subtitle: 'Send, receive and read text messages',
                          granted: _sms,
                          onTap: () => _request(0),
                        ),
                        _permCard(
                          icon: Icons.contacts_outlined,
                          title: 'Contacts',
                          subtitle:
                              'Show saved names instead of raw numbers',
                          granted: _contacts,
                          onTap: () => _request(1),
                        ),
                        _permCard(
                          icon: Icons.notifications_active_outlined,
                          title: 'Notifications',
                          subtitle: 'Delivery reports and bulk campaign alerts',
                          granted: _notifications,
                          onTap: () => _request(2),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: context.cAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16))),
                    onPressed: _busy ? null : _enterApp,
                    child: Text('Continue',
                        style:
                            TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: _enterApp,
                    child: Text('Not now',
                        style: TextStyle(
                            color: context.cSoft,
                            fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _enterApp() {
    final data = AppData.instance;
    final navigator = Navigator.of(context);
    unawaited(data.update(onboardingDone: true));
    // Import in the background; never block the first usable screen.
    unawaited(data.syncDeviceContacts(force: true));
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AppRoot()),
      (_) => false,
    );
  }

  Widget _permCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool granted,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: context.cSurface.o(0.65),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: context.isDark ? Colors.white.o(0.14) : Colors.white.o(0.7)),
            ),
            child: Row(children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: (granted ? kSuccessGreen : context.cAccent).o(0.12),
                child: Icon(icon,
                    color: granted ? kSuccessGreen : context.cAccent, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: context.cTxt)),
                    Text(subtitle,
                        style: TextStyle(fontSize: 11.5, color: context.cSoft)),
                  ],
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: granted
                      ? kSuccessGreen
                      : (context.isDark ? Colors.white.o(0.16) : Colors.black12),
                ),
                child: Icon(
                  granted ? Icons.check_rounded : Icons.chevron_right_rounded,
                  color: granted ? Colors.white : context.cTxt,
                  size: 18,
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
