import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  PermissionService._();

  static Future<bool> requestSmsPermissions() async {
    final statuses = await [
      Permission.sms,
      Permission.phone,
    ].request();
    return statuses.values.every((s) => s.isGranted || s.isLimited);
  }

  static Future<bool> requestContactsPermission() async {
    final statuses = await [Permission.contacts].request();
    return statuses.values.every((s) => s.isGranted || s.isLimited);
  }

  static Future<bool> requestNotificationsPermission() async {
    final statuses = await [Permission.notification].request();
    return statuses.values.every((s) => s.isGranted || s.isLimited);
  }

  static Future<bool> get hasSms async => Permission.sms.isGranted;

  static Future<bool> get hasContacts async => Permission.contacts.isGranted;

  static Future<bool> get hasNotifications async =>
      Permission.notification.isGranted;

  static Future<void> openSystemSettings() async {
    try {
      await openAppSettings();
    } catch (_) {
      // Unsupported on some desktop platforms — no-op.
    }
  }
}
