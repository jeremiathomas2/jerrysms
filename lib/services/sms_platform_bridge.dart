import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWasm, kIsWeb;
import 'package:flutter/services.dart';

import '../models/message.dart';
import '../models/sim_profile.dart';
import '../models/whatsapp.dart';
import 'helpers.dart';

class IncomingSms {
  final String phoneNumber;
  final String body;
  final DateTime timestamp;
  const IncomingSms({
    required this.phoneNumber,
    required this.body,
    required this.timestamp,
  });
}

/// Bridge between the UI layer and the device SMS capabilities.
///
/// On Android every call is forwarded to the native Kotlin plugin
/// (`SmsPlugin.kt` over `com.jeresms/sms`). On any other platform — and
/// whenever the native side fails — calls fall back to a timed local
/// simulation so the full app remains usable for development/demo.
class SmsPlatformBridge {
  SmsPlatformBridge._();

  static const MethodChannel _channel = MethodChannel('com.jeresms/sms');
  static const EventChannel _eventChannel =
      EventChannel('com.jeresms/sms_received');

  static final StreamController<IncomingSms> _incomingController =
      StreamController<IncomingSms>.broadcast();
  static Stream<IncomingSms> get incomingStream => _incomingController.stream;
  static StreamSubscription? _nativeIncomingSub;

  /// SIMs currently offered to the UI. Replaced by real subscriptions when a
  /// native [refreshSims] call succeeds.
  static List<SimProfile> availableSims = const [
    SimProfile(id: 1, carrierName: 'Vodacom', label: 'SIM 1'),
    SimProfile(id: 2, carrierName: 'Airtel', label: 'SIM 2'),
  ];

  static bool get _ioAvailable => !kIsWeb && !kIsWasm;

  static bool get nativeAvailable {
    if (!_ioAvailable) return false;
    try {
      return Platform.isAndroid;
    } catch (_) {
      return false;
    }
  }

  /// True when running under `flutter test`. Background timers are gated on
  /// this so they never outlive the widget tree inside widget tests.
  static bool get isTestEnvironment {
    if (!_ioAvailable) return false;
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  /// Queries the native SubscriptionManager-backed SIM list. Defensive about
  /// the payload shape (list of maps or JSON string) so older plugin builds
  /// keep working.
  static Future<void> refreshSims() async {
    if (!nativeAvailable) return;
    try {
      final result = await _channel.invokeMethod('getSimCards');
      final List<dynamic> raw;
      if (result is String) {
        final decoded = jsonDecode(result);
        raw = decoded is List ? decoded : [];
      } else if (result is List) {
        raw = result;
      } else {
        raw = [];
      }
      if (raw.isEmpty) return;
      availableSims = [
        for (var i = 0; i < raw.length; i++)
          _simFromMap(raw[i], fallbackIndex: i),
      ];
    } catch (_) {
      // Keep defaults.
    }
  }

  /// Reads the device address book through the native ContactsContract query.
  /// Returns entries shaped `{name, phoneNumber}`; empty when unavailable.
  static Future<List<Map<String, String>>> fetchDeviceContacts() async {
    if (!nativeAvailable) return const [];
    try {
      final result = await _channel.invokeMethod('getContacts');
      List<dynamic> raw;
      if (result is String) {
        final decoded = jsonDecode(result);
        raw = decoded is List ? decoded : [];
      } else if (result is List) {
        raw = result;
      } else {
        raw = const [];
      }
      return [
        for (final entry in raw)
          {
            'name':
                entry is Map ? (entry['name']?.toString() ?? '') : '',
            'phoneNumber': entry is Map
                ? (entry['phoneNumber']?.toString() ?? '')
                : '',
          }
      ];
    } catch (_) {
      return const [];
    }
  }

  static SimProfile _simFromMap(dynamic entry, {required int fallbackIndex}) {
    Map<String, dynamic> map;
    if (entry is Map) {
      map = entry.map((k, v) => MapEntry(k.toString(), v));
    } else if (entry is String) {
      try {
        map = (jsonDecode(entry) as Map).map((k, v) => MapEntry(k.toString(), v));
      } catch (_) {
        map = {};
      }
    } else {
      map = {};
    }
    final slot = (map['slot'] as num?)?.toInt() ?? fallbackIndex;
    final carrier =
        (map['carrierName'] as String?) ?? (map['displayName'] as String?) ?? '';
    return SimProfile(
      id: slot + 1,
      carrierName: carrier.isEmpty ? 'SIM ${slot + 1}' : carrier,
      label: 'SIM ${slot + 1}',
    );
  }

  static void startIncomingListener() {
    if (!nativeAvailable || _nativeIncomingSub != null) return;
    try {
      _nativeIncomingSub =
          _eventChannel.receiveBroadcastStream().listen((data) {
        try {
          Map<String, dynamic> map;
          if (data is String) {
            map = (jsonDecode(data) as Map)
                .map((k, v) => MapEntry(k.toString(), v));
          } else if (data is Map) {
            map = data.map((k, v) => MapEntry(k.toString(), v));
          } else {
            return;
          }
          _incomingController.add(IncomingSms(
            phoneNumber: map['phoneNumber']?.toString() ?? '',
            body: map['message']?.toString() ?? '',
            timestamp: DateTime.fromMillisecondsSinceEpoch(
                (map['timestamp'] as num?)?.toInt() ?? 0),
          ));
        } catch (_) {}
      }, onError: (_) {});
    } catch (_) {
      _nativeIncomingSub = null;
    }
  }

  /// Sends one text message. Returns the resulting [MessageStatus].
  ///
  /// Real path: `SmsManager.sendTextMessage` on the requested SIM; the native
  /// side resolves only after the SENT broadcast. Simulated path mirrors the
  /// original reference behaviour (~350 ms then success).
  static Future<MessageStatus> sendSms({
    required String to,
    required String body,
    required int simId,
  }) async {
    final number = normalizePhone(to);
    if (number.isEmpty || body.trim().isEmpty) return MessageStatus.failed;
    if (nativeAvailable) {
      try {
        await _channel.invokeMethod('sendSMS', {
          'phoneNumber': number,
          'message': body,
          'simSlot': simId - 1,
        });
        return MessageStatus.sent;
      } catch (_) {
        return MessageStatus.failed;
      }
    }
    await Future.delayed(const Duration(milliseconds: 350));
    return MessageStatus.sent;
  }

  static bool? whatsAppAvailability(String phone,
      {bool detectionEnabled = true}) =>
      whatsAppAvailabilityFor(phone, detectionEnabled: detectionEnabled);
}
