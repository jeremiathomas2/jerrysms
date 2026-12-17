enum MessageDirection { incoming, outgoing }

enum MessageStatus { draft, pending, sending, sent, delivered, failed }

MessageStatus messageStatusFromString(String value) {
  for (final s in MessageStatus.values) {
    if (s.name == value) return s;
  }
  return MessageStatus.sent;
}

class SmsMessageModel {
  String id;
  String body;
  MessageDirection direction;
  MessageStatus status;
  DateTime timestamp;
  String simLabel;
  bool read;

  /// Id of the message this one replies to (null when not a reply).
  String? replyToId;

  /// Short preview of the quoted message ("Name: text") for inline display.
  String? replyPreview;

  /// Emoji reactions attached to this message (e.g. ['❤️', '👍']).
  List<String> reactions;

  /// Pinned/starred for quick reference (bulk select → Star).
  bool starred;

  SmsMessageModel({
    required this.id,
    required this.body,
    required this.direction,
    required this.status,
    required this.timestamp,
    this.simLabel = 'SIM 1',
    this.read = true,
    this.replyToId,
    this.replyPreview,
    List<String>? reactions,
    this.starred = false,
  }) : reactions = reactions ?? [];

  Map<String, dynamic> toMap(String conversationId) => {
        'id': id,
        'conversation_id': conversationId,
        'body': body,
        'direction': direction.index,
        'status': status.name,
        'timestamp': timestamp.millisecondsSinceEpoch,
        'sim_label': simLabel,
        'read': read ? 1 : 0,
        'reply_to_id': replyToId,
        'reply_preview': replyPreview,
        'reactions': reactions.join('\u0001'),
        'starred': starred ? 1 : 0,
      };

  factory SmsMessageModel.fromMap(Map<String, dynamic> map) => SmsMessageModel(
        id: map['id'] as String,
        body: map['body'] as String? ?? '',
        direction: MessageDirection.values[(map['direction'] as int?) ?? 0],
        status: messageStatusFromString(map['status'] as String? ?? 'sent'),
        timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int? ?? 0),
        simLabel: map['sim_label'] as String? ?? 'SIM 1',
        read: ((map['read'] as int?) ?? 1) == 1,
        replyToId: map['reply_to_id'] as String?,
        replyPreview: map['reply_preview'] as String?,
        reactions: _decodeReactions(map['reactions'] as String?),
        starred: ((map['starred'] as int?) ?? 0) == 1,
      );

  static List<String> _decodeReactions(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    return raw.split('\u0001').where((e) => e.trim().isNotEmpty).toList();
  }
}
