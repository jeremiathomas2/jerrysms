import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../services/app_data.dart';
import '../../services/sms_platform_bridge.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_sheet.dart';
import '../../widgets/section_label.dart';
import '../bulk/campaign_history_screen.dart';
import '../messages/archived_screen.dart';
import '../messages/blocked_numbers_screen.dart';
import '../scheduled/scheduled_sms_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AppData data = AppData.instance;

  Widget _profileHeader() {
    return GlassCard(
      radius: 22,
      opacity: 0.65,
      child: Row(children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
              color: context.cAccent, shape: BoxShape.circle),
          child:
              Icon(Icons.sms_rounded, color: Colors.white, size: 26),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('JerrySMS',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: context.cTxt)),
              Text('Advanced SMS, Contacts & Bulk Messaging',
                  style: TextStyle(fontSize: 11.5, color: context.cSoft)),
            ],
          ),
        ),
      ]),
    );
  }

  String _simSubtitle() {
    switch (data.defaultSimId) {
      case 1:
        final s = SmsPlatformBridge.availableSims.first;
        return '${s.label} — ${s.carrierName}';
      case 2:
        if (SmsPlatformBridge.availableSims.length > 1) {
          final s = SmsPlatformBridge.availableSims[1];
          return '${s.label} — ${s.carrierName}';
        }
        return 'Ask every time';
      default:
        return 'Ask every time';
    }
  }

  void _pickDefaultSim() {
    showGlassSheet(context, title: 'Default SMS SIM', children: [
      GlassSheetAction(
          icon: Icons.help_outline_rounded,
          label: 'Ask every time',
          onTap: () => data.update(defaultSimId: 0)),
      ...SmsPlatformBridge.availableSims.map(
        (s) => GlassSheetAction(
            icon: Icons.sim_card_rounded,
            label: '${s.label} — ${s.carrierName}',
            onTap: () => data.update(defaultSimId: s.id)),
      ),
    ]);
  }

  void _showSoundPicker() {
    final labels = [
      'Incoming SMS',
      'Sent SMS',
      'Delivered SMS',
      'Failed SMS',
      'Bulk completion'
    ];
    showGlassSheet(context,
        title: 'Notification Sounds',
        children: labels
            .map((l) => GlassSheetAction(
                icon: Icons.music_note_rounded,
                label: '$l — Default',
                onTap: () => showGlassSnack(context, '$l sound updated')))
            .toList());
  }

  void _showDefaultAppFlow() {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: context.cSurface.o(0.95),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Set JerrySMS as your default SMS app',
            style: TextStyle(
                color: context.cTxt,
                fontWeight: FontWeight.w800,
                fontSize: 15)),
        content: Text(
            'This allows JerrySMS to manage your SMS messages, send and '
            'receive messages, and provide full messaging functionality.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text('Not Now')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: context.cAccent,
                foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(dialogCtx);
              showGlassSnack(context,
                  'Opening Android default-apps settings…',
                  icon: Icons.settings_rounded);
            },
            child: Text('Set as Default'),
          ),
        ],
      ),
    );
  }

  Widget _switchRow(
      IconData icon, String label, bool value, ValueChanged<bool> onChanged) {
    return Row(children: [
      Icon(icon, color: context.cTxt, size: 20),
      const SizedBox(width: 12),
      Expanded(
          child: Text(label,
              style: TextStyle(
                  fontSize: 13.5,
                  color: context.isDark ? Colors.white : Colors.black87,
                  fontWeight: FontWeight.w500))),
      Switch(value: value, onChanged: onChanged),
    ]);
  }

  Widget _navRow(
      IconData icon, String label, String? subtitle, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      child: Row(children: [
        Icon(icon, color: context.cTxt, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 13.5,
                      color: context.isDark ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.w500)),
              if (subtitle != null)
                Text(subtitle,
                    style: TextStyle(
                        fontSize: 11.5, color: context.cFaint)),
            ],
          ),
        ),
        if (onTap != null)
          Icon(Icons.chevron_right_rounded, color: context.cFaint),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: data,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
              title: Text('Settings',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: context.cTxt))),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            children: [
              _profileHeader(),
              const SectionLabel('General', icon: Icons.tune_rounded),
              GlassCard(
                child: Column(children: [
                  _navRow(Icons.sim_card_rounded, 'Default SMS SIM',
                      _simSubtitle(), _pickDefaultSim),
                  const Divider(height: 18),
                  _switchRow(Icons.verified_rounded, 'Confirm before bulk SMS',
                      data.confirmBeforeBulk,
                      (v) => data.update(confirmBeforeBulk: v)),
                  const Divider(height: 18),
                  _switchRow(Icons.save_rounded, 'Auto-save drafts',
                      data.autoSaveDrafts,
                      (v) => data.update(autoSaveDrafts: v)),
                  const Divider(height: 18),
                  _switchRow(Icons.mark_email_read_rounded,
                      'Mark as read when opened', data.markReadOnOpen,
                      (v) => data.update(markReadOnOpen: v)),
                ]),
              ),
              const SectionLabel('Messages', icon: Icons.sms_rounded),
              GlassCard(
                child: Column(children: [
                  _switchRow(Icons.done_all_rounded, 'Delivery reports',
                      data.deliveryReports,
                      (v) => data.update(deliveryReports: v)),
                  const Divider(height: 18),
                  _switchRow(Icons.replay_rounded, 'Auto-retry failed messages',
                      data.autoRetry, (v) => data.update(autoRetry: v)),
                  const Divider(height: 18),
                  _navRow(Icons.schedule_send_rounded, 'Scheduled SMS',
                      '${data.scheduledMessages.length} pending', () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const ScheduledSmsScreen()));
                  }),
                  const Divider(height: 18),
                  _navRow(Icons.archive_rounded, 'Archived conversations',
                      null, () {
                    Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const ArchivedScreen()));
                  }),
                ]),
              ),
              const SectionLabel('Notifications',
                  icon: Icons.notifications_active_rounded),
              GlassCard(
                child: Column(children: [
                  _switchRow(Icons.mark_chat_unread_rounded,
                      'Incoming SMS notifications', data.notifyIncoming,
                      (v) => data.update(notifyIncoming: v)),
                  const Divider(height: 18),
                  _switchRow(Icons.done_all_rounded, 'Delivered notifications',
                      data.notifyDelivered,
                      (v) => data.update(notifyDelivered: v)),
                  const Divider(height: 18),
                  _switchRow(Icons.error_outline_rounded,
                      'Failed SMS notifications', data.notifyFailed,
                      (v) => data.update(notifyFailed: v)),
                  const Divider(height: 18),
                  _switchRow(Icons.campaign_rounded,
                      'Bulk SMS completion alerts', data.notifyBulkComplete,
                      (v) => data.update(notifyBulkComplete: v)),
                  const Divider(height: 18),
                  _navRow(Icons.music_note_rounded, 'Notification sounds',
                      'Incoming · Sent · Delivered · Failed',
                      _showSoundPicker),
                ]),
              ),
              const SectionLabel('Contacts', icon: Icons.contacts_rounded),
              GlassCard(
                child: Column(children: [
                  _navRow(Icons.chat_rounded, 'WhatsApp detection',
                      data.whatsAppDetection, () {
                    data.update(
                        whatsAppDetection:
                            data.whatsAppDetection == 'On' ? 'Off' : 'On');
                  }),
                  const Divider(height: 18),
                  _navRow(Icons.block_rounded, 'Blocked numbers',
                      '${data.blockedNumbers.length} blocked', () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const BlockedNumbersScreen()));
                  }),
                ]),
              ),
              const SectionLabel('Bulk SMS', icon: Icons.campaign_rounded),
              GlassCard(
                child: Column(children: [
                  _navRow(Icons.history_rounded, 'Campaign history',
                      '${data.campaigns.length} campaigns', () {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                const CampaignHistoryScreen()));
                  }),
                ]),
              ),
              const SectionLabel('Privacy', icon: Icons.lock_rounded),
              GlassCard(
                child: Column(children: [
                  _switchRow(Icons.lock_outline_rounded, 'App lock',
                      data.appLock, (v) => data.update(appLock: v)),
                  const Divider(height: 18),
                  _switchRow(Icons.fingerprint_rounded,
                      'Biometric authentication', data.biometric,
                      (v) =>
                          data.update(biometric: v && data.appLock)),
                  const Divider(height: 18),
                  _switchRow(Icons.visibility_off_rounded,
                      'Hide message preview', data.hidePreview,
                      (v) => data.update(hidePreview: v)),
                ]),
              ),
              const SectionLabel('Appearance', icon: Icons.palette_rounded),
              GlassCard(
                child: Column(children: [
                  _switchRow(Icons.dark_mode_rounded, 'Dark mode',
                      data.darkMode, (v) {
                    data.update(darkMode: v);
                    showGlassSnack(context,
                        v ? 'Dark mode on' : 'Light mode on',
                        icon: Icons.dark_mode_rounded);
                  }),
                ]),
              ),
              const SectionLabel('Backup', icon: Icons.backup_rounded),
              GlassCard(
                child: Column(children: [
                  _navRow(Icons.cloud_upload_outlined,
                      'Backup groups & settings', null, () {
                    showGlassSnack(context, 'Backup created locally',
                        icon: Icons.cloud_done_rounded);
                  }),
                  const Divider(height: 18),
                  _navRow(Icons.cloud_download_outlined,
                      'Restore from backup', null, () {
                    showGlassSnack(
                        context, 'Restore feature — select a backup file',
                        icon: Icons.info_outline_rounded);
                  }),
                ]),
              ),
              const SectionLabel('About', icon: Icons.info_outline_rounded),
              GlassCard(
                child: Column(children: [
                  const _NavRowStatic(Icons.apps_rounded, 'JerrySMS version',
                      '2.0.0 (build 2)'),
                  const Divider(height: 18),
                  _navRow(Icons.privacy_tip_outlined, 'Privacy policy', null,
                      () {}),
                  const Divider(height: 18),
                  _navRow(Icons.description_outlined, 'Terms of service', null,
                      () {}),
                  const Divider(height: 18),
                  _navRow(Icons.perm_device_information_rounded,
                      'Set as default SMS app',
                      'Required for full functionality',
                      _showDefaultAppFlow),
                ]),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NavRowStatic extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  const _NavRowStatic(this.icon, this.label, this.subtitle);

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Icon(icon, color: context.cTxt, size: 20),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 13.5,
                    color: context.isDark ? Colors.white : Colors.black87,
                    fontWeight: FontWeight.w500)),
            Text(subtitle,
                style: TextStyle(fontSize: 11.5, color: context.cFaint)),
          ],
        ),
      ),
    ]);
  }
}
