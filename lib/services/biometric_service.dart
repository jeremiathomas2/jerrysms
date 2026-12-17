import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

/// Device-credential / biometric authentication for the app lock.
///
/// Delegates to the platform's native authentication prompt (Android device
/// credential) so no third-party plugin is required. On platforms without a
/// native implementation [isAvailable] returns false and the lock screen
/// falls back to the PIN.
class BiometricService {
  BiometricService._();

  static const MethodChannel _channel = MethodChannel('com.jeresms/auth');

  static bool get _ioAvailable => !kIsWeb;

  /// True when the device has an enrolled biometric/credential the user can
  /// authenticate with.
  static Future<bool> isAvailable() async {
    if (!_ioAvailable) return false;
    try {
      if (!Platform.isAndroid && !Platform.isIOS) return false;
      final ok = await _channel.invokeMethod<bool>('canAuthenticate');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Shows the OS authentication prompt, resolving true only on success.
  static Future<bool> authenticate({String reason = 'Unlock JerrySMS'}) async {
    if (!_ioAvailable) return false;
    try {
      final ok =
          await _channel.invokeMethod<bool>('authenticate', {'reason': reason});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
