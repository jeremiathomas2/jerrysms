class ScheduledMessage {
  final String id;
  String recipient;
  String phone;
  String message;
  DateTime when;
  bool sent;

  ScheduledMessage({
    required this.id,
    required this.recipient,
    this.phone = '',
    required this.message,
    required this.when,
    this.sent = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'recipient': recipient,
        'phone': phone,
        'message': message,
        'when_at': when.millisecondsSinceEpoch,
        'sent': sent ? 1 : 0,
      };

  factory ScheduledMessage.fromMap(Map<String, dynamic> map) =>
      ScheduledMessage(
        id: map['id'] as String,
        recipient: map['recipient'] as String? ?? '',
        phone: map['phone'] as String? ?? '',
        message: map['message'] as String? ?? '',
        when:
            DateTime.fromMillisecondsSinceEpoch(map['when_at'] as int? ?? 0),
        sent: ((map['sent'] as int?) ?? 0) == 1,
      );
}
