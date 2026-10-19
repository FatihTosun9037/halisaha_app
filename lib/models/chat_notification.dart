class ChatNotification {
  const ChatNotification({
    required this.id,
    required this.matchId,
    required this.senderName,
    required this.matchTitle,
    required this.body,
    required this.createdAt,
    required this.isRead,
  });

  final String id;
  final String matchId;
  final String senderName;
  final String matchTitle;
  final String body;
  final DateTime createdAt;
  final bool isRead;

  factory ChatNotification.fromJson(Map<String, dynamic> json) {
    return ChatNotification(
      id: json['id'].toString(),
      matchId: json['match_id'].toString(),
      senderName: _text(json['sender_name'], 'Oyuncu'),
      matchTitle: _text(json['match_title'], 'Maç'),
      body: json['body']?.toString() ?? '',
      createdAt: DateTime.parse(json['created_at'].toString()).toLocal(),
      isRead: json['read_at'] != null,
    );
  }
}

String _text(Object? value, String fallback) {
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty) return fallback;
  return text;
}
