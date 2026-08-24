import 'dart:convert';

enum CampaignStatus { draft, queued, sending, completed, partiallyCompleted, failed, cancelled }

CampaignStatus campaignStatusFromString(String value) {
  for (final s in CampaignStatus.values) {
    if (s.name == value) return s;
  }
  return CampaignStatus.draft;
}

class CampaignModel {
  final String id;
  String name;
  String message;
  final DateTime date;
  int recipients;
  int sent;
  int delivered;
  int failed;
  int pending;
  CampaignStatus status;

  /// Normalized phone numbers this campaign targets, in send order.
  List<String> recipientsList;

  CampaignModel({
    required this.id,
    required this.name,
    required this.message,
    required this.date,
    required this.recipients,
    this.sent = 0,
    this.delivered = 0,
    this.failed = 0,
    this.pending = 0,
    this.status = CampaignStatus.draft,
    List<String>? recipientsList,
  }) : recipientsList = recipientsList ?? [];

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'message': message,
        'date': date.millisecondsSinceEpoch,
        'recipients': recipients,
        'sent': sent,
        'delivered': delivered,
        'failed': failed,
        'pending': pending,
        'status': status.name,
        'recipients_json': jsonEncode(recipientsList),
      };

  factory CampaignModel.fromMap(Map<String, dynamic> map) => CampaignModel(
        id: map['id'] as String,
        name: map['name'] as String? ?? '',
        message: map['message'] as String? ?? '',
        date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int? ?? 0),
        recipients: (map['recipients'] as int?) ?? 0,
        sent: (map['sent'] as int?) ?? 0,
        delivered: (map['delivered'] as int?) ?? 0,
        failed: (map['failed'] as int?) ?? 0,
        pending: (map['pending'] as int?) ?? 0,
        status: campaignStatusFromString(map['status'] as String? ?? 'draft'),
        recipientsList: _decodeList(map['recipients_json'] as String?),
      );

  static List<String> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded.map((e) => e.toString()).toList();
    } catch (_) {}
    return [];
  }
}
