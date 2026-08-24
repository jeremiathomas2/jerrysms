import 'package:flutter/material.dart';

import '../services/helpers.dart';
import '../theme/app_colors.dart';
import 'message.dart';
import 'whatsapp.dart';

class ConversationModel {
  final String id;
  String contactName;
  final String phoneNumber;
  final Color avatarColor;
  final bool isSaved;
  bool pinned;
  bool muted;
  bool archived;
  bool blocked;
  int unreadCount;
  List<SmsMessageModel> messages;
  String draft;

  ConversationModel({
    required this.id,
    required this.contactName,
    required this.phoneNumber,
    required this.avatarColor,
    this.isSaved = true,
    this.pinned = false,
    this.muted = false,
    this.archived = false,
    this.blocked = false,
    this.unreadCount = 0,
    List<SmsMessageModel>? messages,
    this.draft = '',
  }) : messages = messages ?? [];

  SmsMessageModel? get lastMessage => messages.isEmpty ? null : messages.last;

  bool? get hasWhatsApp => whatsAppAvailabilityFor(phoneNumber);

  Map<String, dynamic> toMap() => {
        'id': id,
        'contact_name': contactName,
        'phone': phoneNumber,
        'avatar_color': avatarColor.toARGB32(),
        'is_saved': isSaved ? 1 : 0,
        'pinned': pinned ? 1 : 0,
        'muted': muted ? 1 : 0,
        'archived': archived ? 1 : 0,
        'blocked': blocked ? 1 : 0,
        'unread_count': unreadCount,
        'draft': draft,
      };

  factory ConversationModel.fromMap(Map<String, dynamic> map) =>
      ConversationModel(
        id: map['id'] as String,
        contactName: map['contact_name'] as String? ?? '',
        phoneNumber: map['phone'] as String? ?? '',
        avatarColor: Color(map['avatar_color'] as int? ?? kAccentDarkBlue.toARGB32()),
        isSaved: ((map['is_saved'] as int?) ?? 1) == 1,
        pinned: ((map['pinned'] as int?) ?? 0) == 1,
        muted: ((map['muted'] as int?) ?? 0) == 1,
        archived: ((map['archived'] as int?) ?? 0) == 1,
        blocked: ((map['blocked'] as int?) ?? 0) == 1,
        unreadCount: (map['unread_count'] as int?) ?? 0,
        draft: map['draft'] as String? ?? '',
      );

  static Color colorForNewConversation(String seedName) {
    var hash = 0;
    for (final unit in normalizePhone(seedName).codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return kAvatarPalette[hash % kAvatarPalette.length];
  }
}
