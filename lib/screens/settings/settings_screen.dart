import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../theme/adaptive.dart';

import '../../services/app_data.dart';
import '../../services/biometric_service.dart';
import '../../services/permission_service.dart';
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
import 'legal_doc_screen.dart';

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

  String _themeLabel(String pref) {
    switch (pref) {
      case 'dark':
        return 'Dark';
      case 'system':
        return 'System';
      case 'light':
      default:
        return 'Light';
    }
  }

  void _pickThemeMode() {
    showGlassSheet(context, title: 'Appearance', children: [
      GlassSheetAction(
        icon: Icons.light_mode_rounded,
        label: 'Light',
        onTap: () => data.update(themePreference: 'light'),
      ),
      GlassSheetAction(
        icon: Icons.dark_mode_rounded,
        label: 'Dark',
        onTap: () => data.update(themePreference: 'dark'),
      ),
      GlassSheetAction(
        icon: Icons.brightness_auto_rounded,
        label: 'System',
        onTap: () => data.update(themePreference: 'system'),
      ),
    ]);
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
            label: '${s.label} - ${s.carrierName}',
            onTap: () => data.update(defaultSimId: s.id)),
      ),
    ]);
  }

  static const Map<String, String> _soundCategories = {
    'incoming': 'Incoming SMS',
    'sent': 'Sent SMS',
    'delivered': 'Delivered SMS',
    'failed': 'Failed SMS',
    'bulk': 'Bulk completion',
  };

  String _soundSummary() {
    final selected = _soundCategories.keys
        .map((k) => data.notificationSounds[k] ?? 'Default')
        .toSet();
    if (selected.length == 1) return 'All: ${selected.first}';
    return 'Incoming · Sent · Delivered · Failed';
  }

  String _formatBackupAt(DateTime at) {
    final d = at.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} '
        '${two(d.hour)}:${two(d.minute)}';
  }

  void _showSoundPicker() {
    showGlassSheet(context, title: 'Notification sounds', children: [
      for (final entry in _soundCategories.entries)
        GlassSheetAction(
          icon: Icons.music_note_rounded,
          label: '${entry.value} — ${data.notificationSounds[entry.key] ?? 'Default'}',
          onTap: () => _pickSoundFor(entry.key, entry.value),
        ),
    ]);
  }

  void _pickSoundFor(String category, String label) {
    showGlassSheet(context, title: '$label sound', children: [
      for (final option in AppData.soundOptions)
        GlassSheetAction(
          icon: (data.notificationSounds[category] ?? 'Default') == option
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          label: option,
          onTap: () async {
            await data.setNotificationSound(category, option);
            if (mounted) showGlassSnack(context, '$label sound set to $option');
          },
        ),
    ]);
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
            onPressed: () async {
              Navigator.pop(dialogCtx);
              await PermissionService.openSystemSettings();
              if (mounted) {
                showGlassSnack(context, 'Opening system settings…',
                    icon: Icons.settings_rounded);
              }
            },
            child: Text('Set as Default'),
          ),
        ],
      ),
    );
  }

  Future<void> _backupNow() async {
    final path = await data.exportBackup();
    if (!mounted) return;
    if (path == null) {
      showGlassSnack(context, 'Backup unavailable on this device',
          icon: Icons.error_outline_rounded);
      return;
    }
    showGlassSnack(context, 'Backup saved: ${p.basename(path)}',
        icon: Icons.cloud_done_rounded);
  }

  Future<void> _restoreBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: context.cSurface.o(0.95),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Restore from backup',
            style: TextStyle(
                color: context.cTxt,
                fontWeight: FontWeight.w800,
                fontSize: 15)),
        content: const Text(
            'This restores your settings and groups from the most recent '
            'backup file and overwrites the current ones.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: context.cAccent,
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final count = await data.restoreLatestBackup();
    if (!mounted) return;
    if (count == null) {
      showGlassSnack(context, 'No backup file found',
          icon: Icons.info_outline_rounded);
    } else {
      showGlassSnack(context, 'Restored settings and $count group(s)',
          icon: Icons.settings_backup_restore_rounded);
    }
  }

  Future<void> _toggleAppLock(bool enable) async {
    if (enable) {
      final pin = await _promptNewPin();
      if (pin == null) {
        if (mounted) setState(() {});
        return;
      }
      await data.setAppLockPin(pin);
      await data.update(appLock: true);
      // Don't immediately gate the user who is still in Settings.
      data.unlock();
      if (mounted) showGlassSnack(context, 'App lock enabled');
    } else {
      await data.update(appLock: false, biometric: false);
      await data.clearAppLockPin();
      if (mounted) showGlassSnack(context, 'App lock disabled');
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleBiometric(bool enable) async {
    if (enable) {
      final available = await BiometricService.isAvailable();
      if (!available) {
        if (mounted) {
          showGlassSnack(
              context, 'Biometric unlock is not available on this device',
              icon: Icons.info_outline_rounded);
          setState(() {});
        }
        return;
      }
    }
    await data.update(biometric: enable);
    if (mounted) setState(() {});
  }

  Future<void> _changePin() async {
    final pin = await _promptNewPin();
    if (pin == null) return;
    await data.setAppLockPin(pin);
    if (mounted) showGlassSnack(context, 'PIN updated');
  }

  Future<String?> _promptNewPin() async {
    final pinCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final error = ValueNotifier<String?>(null);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: context.cSurface.o(0.95),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Set app-lock PIN',
            style: TextStyle(
                color: context.cTxt,
                fontWeight: FontWeight.w800,
                fontSize: 15)),
        content: ValueListenableBuilder<String?>(
          valueListenable: error,
          builder: (context, err, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pinCtrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: '4-digit PIN', counterText: ''),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: confirmCtrl,
                keyboardType: TextInputType.number,
                maxLength: 4,
                obscureText: true,
                decoration: const InputDecoration(
                    labelText: 'Confirm PIN', counterText: ''),
              ),
              if (err != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(err,
                      style: const TextStyle(color: kFailRed, fontSize: 12)),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: context.cAccent,
                foregroundColor: Colors.white),
            onPressed: () {
              final pin = pinCtrl.text.trim();
              if (pin.length != 4 || int.tryParse(pin) == null) {
                error.value = 'Enter exactly 4 digits';
                return;
              }
              if (pin != confirmCtrl.text.trim()) {
                error.value = 'PINs do not match';
                return;
              }
              Navigator.pop(dialogCtx, pin);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    pinCtrl.dispose();
    confirmCtrl.dispose();
    error.dispose();
    return result;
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
                  color: context.cTxt,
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
                      color: context.cTxt,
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

  Widget _buildSettingItem(int index) {
    switch (index) {
      case 0:
        return _profileHeader();
      case 1:
        return const SectionLabel('General', icon: Icons.tune_rounded);
      case 2:
        return GlassCard(
          child: Column(children: [
            _navRow(Icons.sim_card_rounded, 'Default SMS SIM',
                _simSubtitle(), _pickDefaultSim),
            const Divider(height: 18),
            _switchRow(Icons.verified_rounded, 'Confirm before bulk SMS',
                data.confirmBeforeBulk,
                (v) => data.update(confirmBeforeBulk: v)),
            const Divider(height: 18),
            _switchRow(Icons.save_rounded, 'Auto-save drafts',
                data.autoSaveDrafts, (v) => data.update(autoSaveDrafts: v)),
            const Divider(height: 18),
            _switchRow(Icons.mark_email_read_rounded,
                'Mark as read when opened', data.markReadOnOpen,
                (v) => data.update(markReadOnOpen: v)),
          ]),
        );
      case 3:
        return const SectionLabel('Messages', icon: Icons.sms_rounded);
      case 4:
        return GlassCard(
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
            _navRow(Icons.archive_rounded, 'Archived conversations', null, () {
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ArchivedScreen()));
            }),
          ]),
        );
      case 5:
        return const SectionLabel('Notifications',
            icon: Icons.notifications_active_rounded);
      case 6:
        return GlassCard(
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
                _soundSummary(), _showSoundPicker),
          ]),
        );
      case 7:
        return const SectionLabel('Contacts', icon: Icons.contacts_rounded);
      case 8:
        return GlassCard(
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
        );
      case 9:
        return const SectionLabel('Bulk SMS', icon: Icons.campaign_rounded);
      case 10:
        return GlassCard(
          child: Column(children: [
            _navRow(Icons.history_rounded, 'Campaign history',
                '${data.campaigns.length} campaigns', () {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const CampaignHistoryScreen()));
            }),
          ]),
        );
      case 11:
        return const SectionLabel('Privacy', icon: Icons.lock_rounded);
      case 12:
        return GlassCard(
          child: Column(children: [
            _switchRow(Icons.lock_outline_rounded, 'App lock', data.appLock,
                _toggleAppLock),
            const Divider(height: 18),
            _switchRow(
                Icons.fingerprint_rounded,
                'Biometric authentication',
                data.biometric,
                data.appLock ? ((v) => _toggleBiometric(v)) : ((v) {})),
            if (data.appLock && data.hasAppLockPin) ...[
              const Divider(height: 18),
              _navRow(Icons.password_rounded, 'Change app-lock PIN', null,
                  _changePin),
            ],
            const Divider(height: 18),
            _switchRow(Icons.visibility_off_rounded, 'Hide message preview',
                data.hidePreview, (v) => data.update(hidePreview: v)),
          ]),
        );
      case 13:
        return const SectionLabel('Appearance', icon: Icons.palette_rounded);
      case 14:
        return GlassCard(
          child: Column(children: [
            _navRow(Icons.dark_mode_rounded, 'Appearance',
                _themeLabel(data.themePreference), () => _pickThemeMode()),
          ]),
        );
      case 15:
        return const SectionLabel('Backup', icon: Icons.backup_rounded);
      case 16:
        return GlassCard(
          child: Column(children: [
            _navRow(
                Icons.cloud_upload_outlined,
                'Backup groups & settings',
                data.lastBackupAt == null
                    ? 'No backup yet'
                    : 'Last: ${_formatBackupAt(data.lastBackupAt!)}',
                _backupNow),
            const Divider(height: 18),
            _navRow(Icons.cloud_download_outlined, 'Restore from backup',
                'Restores the most recent backup file', _restoreBackup),
          ]),
        );
      case 17:
        return const SectionLabel('About', icon: Icons.info_outline_rounded);
      case 18:
      default:
        return GlassCard(
          child: Column(children: [
            const _NavRowStatic(
                Icons.apps_rounded, 'JerrySMS version', '2.0.0 (build 2)'),
            const Divider(height: 18),
            _navRow(Icons.privacy_tip_outlined, 'Privacy policy', null, () {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => LegalDocScreen.privacyPolicy()));
            }),
            const Divider(height: 18),
            _navRow(Icons.description_outlined, 'Terms of service', null, () {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => LegalDocScreen.termsOfService()));
            }),
            const Divider(height: 18),
            _navRow(Icons.perm_device_information_rounded,
                'Set as default SMS app',
                'Required for full functionality',
                _showDefaultAppFlow),
          ]),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
          title: Text('Settings',
              style: TextStyle(
                  fontWeight: FontWeight.w800, color: context.cTxt))),
      body: ValueListenableBuilder<int>(
        valueListenable: data.revision,
        builder: (context, _, _) {
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            itemCount: 19,
            itemBuilder: (context, index) => _buildSettingItem(index),
          );
        },
      ),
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
                    color: context.cTxt,
                    fontWeight: FontWeight.w500)),
            Text(subtitle,
                style: TextStyle(fontSize: 11.5, color: context.cFaint)),
          ],
        ),
      ),
    ]);
  }
}
