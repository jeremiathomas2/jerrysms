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

  SmsMessageModel({
    required this.id,
    required this.body,
    required this.direction,
    required this.status,
    required this.timestamp,
    this.simLabel = 'SIM 1',
    this.read = true,
  });

  Map<String, dynamic> toMap(String conversationId) => {
        'id': id,
        'conversation_id': conversationId,
        'body': body,
        'direction': direction.index,
        'status': status.name,
        'timestamp': timestamp.millisecondsSinceEpoch,
        'sim_label': simLabel,
        'read': read ? 1 : 0,
      };

  factory SmsMessageModel.fromMap(Map<String, dynamic> map) => SmsMessageModel(
        id: map['id'] as String,
        body: map['body'] as String? ?? '',
        direction: MessageDirection.values[(map['direction'] as int?) ?? 0],
        status: messageStatusFromString(map['status'] as String? ?? 'sent'),
        timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int? ?? 0),
        simLabel: map['sim_label'] as String? ?? 'SIM 1',
        read: ((map['read'] as int?) ?? 1) == 1,
      );
}
