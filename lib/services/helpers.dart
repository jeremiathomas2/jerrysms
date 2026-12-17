import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/message.dart';
import '../theme/app_colors.dart';

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return '#';
  if (parts.length == 1) return parts.first.characters.first.toUpperCase();
  return (parts.first.characters.first + parts.last.characters.first)
      .toUpperCase();
}

String formatClock(DateTime dt) {
  final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final m = dt.minute.toString().padLeft(2, '0');
  final ampm = dt.hour >= 12 ? 'PM' : 'AM';
  return '$h:$m $ampm';
}

String formatRelativeDay(DateTime dt) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final that = DateTime(dt.year, dt.month, dt.day);
  final diff = today.difference(that).inDays;
  if (diff == 0) return formatClock(dt);
  if (diff == 1) return 'Yesterday';
  if (diff < 7) {
    return const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][dt.weekday - 1];
  }
  return '${dt.day}/${dt.month}/${dt.year % 100}';
}

int smsSegmentCount(String text) {
  if (text.isEmpty) return 0;
  final isGsm7 = RegExp(r'^[\x00-\x7F£€¥]*$').hasMatch(text);
  final singleLimit = isGsm7 ? 160 : 70;
  final multiLimit = isGsm7 ? 153 : 67;
  if (text.length <= singleLimit) return 1;
  return (text.length / multiLimit).ceil();
}

String normalizePhone(String raw) => raw.replaceAll(RegExp(r'[\s\-()]'), '');

/// Lightweight salted hash for the local app-lock PIN.
///
/// The PIN never leaves the device and is only compared locally, so a
/// salted FNV-1a digest is enough to avoid persisting the raw value.
String hashPin(String pin) {
  const salt = 'jerrysms::pin::v1';
  var hash = 0x811c9dc5;
  for (final unit in '$salt$pin'.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

/// Plays the device notification sound for the chosen [label].
///
/// 'None' is silent. Real audio playback is delegated to the platform's
/// system-sound channel; unsupported platforms simply no-op.
Future<void> playNotificationSound(String label) async {
  if (label == 'None') return;
  try {
    await SystemSound.play(SystemSoundType.alert);
  } catch (_) {}
}

Widget statusIcon(MessageStatus status,
    {double size = 15, bool onBubble = false, bool dark = false}) {
  // Bright variants drawn directly on the outgoing accent-blue bubble.
  if (onBubble) {
    switch (status) {
      case MessageStatus.pending:
      case MessageStatus.sending:
        return Icon(Icons.schedule_rounded,
            size: size, color: const Color(0xFFFFD54F));
      case MessageStatus.sent:
        return Icon(Icons.check_rounded,
            size: size + 1, color: Colors.white.o(0.95));
      case MessageStatus.delivered:
        return Icon(Icons.done_all_rounded,
            size: size + 1, color: const Color(0xFF7DF0B0));
      case MessageStatus.failed:
        return Icon(Icons.error_outline_rounded,
            size: size, color: const Color(0xFFFF8A8A));
      case MessageStatus.draft:
        return Icon(Icons.edit_note_rounded,
            size: size, color: Colors.white.o(0.95));
    }
  }
  switch (status) {
    case MessageStatus.pending:
    case MessageStatus.sending:
      return Icon(Icons.schedule_rounded, size: size, color: kPendingAmber);
    case MessageStatus.sent:
      return Icon(Icons.check_rounded,
          size: size + 1,
          color: dark ? kTextSoftDark : Colors.black54);
    case MessageStatus.delivered:
      return Icon(Icons.done_all_rounded,
          size: size + 1,
          color: dark ? const Color(0xFF6EE7A0) : kSuccessGreen);
    case MessageStatus.failed:
      return Icon(Icons.error_outline_rounded, size: size, color: kFailRed);
    case MessageStatus.draft:
      return Icon(Icons.edit_note_rounded,
          size: size, color: dark ? kTextFaintDark : Colors.black45);
  }
}

String statusLabel(MessageStatus status) {
  switch (status) {
    case MessageStatus.pending:
      return 'Pending';
    case MessageStatus.sending:
      return 'Sending';
    case MessageStatus.sent:
      return 'Sent';
    case MessageStatus.delivered:
      return 'Delivered';
    case MessageStatus.failed:
      return 'Failed';
    case MessageStatus.draft:
      return 'Draft';
  }
}
