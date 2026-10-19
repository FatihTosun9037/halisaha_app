class FieldReview {
  const FieldReview({
    required this.userId,
    required this.displayName,
    required this.rating,
    required this.body,
    required this.createdAt,
  });

  final String userId;
  final String displayName;
  final int rating;
  final String body;
  final DateTime createdAt;

  factory FieldReview.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'];
    final name = profile is Map
        ? profile['display_name'] as String?
        : null;

    return FieldReview(
      userId: json['user_id'] as String,
      displayName: (name == null || name.trim().isEmpty) ? 'Oyuncu' : name,
      rating: (json['rating'] as num).toInt(),
      body: json['body'] as String,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }
}
