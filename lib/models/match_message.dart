import '../data/repository_exception.dart';

class MatchMessage {
  const MatchMessage({
    required this.id,
    required this.matchId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    required this.displayName,
  });

  final String id;
  final String matchId;
  final String senderId;
  final String body;
  final DateTime createdAt;
  final String displayName;

  bool get hasResolvedName => displayName != 'Oyuncu';

  MatchMessage copyWith({String? displayName}) {
    return MatchMessage(
      id: id,
      matchId: matchId,
      senderId: senderId,
      body: body,
      createdAt: createdAt,
      displayName: displayName ?? this.displayName,
    );
  }

  factory MatchMessage.fromJson(Map<String, dynamic> json) {
    return MatchMessage(
      id: json['id'].toString(),
      matchId: json['match_id'].toString(),
      senderId: json['sender_id'].toString(),
      body: json['body'] as String,
      createdAt: DateTime.parse(json['created_at'].toString()).toLocal(),
      displayName: _displayName(json['profiles']),
    );
  }
}

String requireMessageBody(String raw) {
  final body = raw.trim();
  if (body.isEmpty) {
    throw const AppRepositoryException('Mesaj boş olamaz.');
  }
  if (body.length > 1000) {
    throw const AppRepositoryException(
      'Mesaj en fazla 1000 karakter olabilir.',
    );
  }
  return body;
}

String _displayName(Object? profile) {
  final raw = switch (profile) {
    Map<String, dynamic> map => map['display_name'],
    List<dynamic> list when list.isNotEmpty && list.first is Map =>
      (list.first as Map)['display_name'],
    _ => null,
  };
  final name = raw?.toString().trim() ?? '';
  if (name.isEmpty) return 'Oyuncu';
  return name;
}
