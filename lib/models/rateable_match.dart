class RateableMatch {
  const RateableMatch({
    required this.matchId,
    required this.title,
    required this.startsAt,
    this.existingRating,
  });

  final String matchId;
  final String title;
  final DateTime startsAt;
  final int? existingRating;

  factory RateableMatch.fromJson(Map<String, dynamic> json) {
    return RateableMatch(
      matchId: json['match_id'] as String,
      title: json['match_title'] as String,
      startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
      existingRating: (json['existing_rating'] as num?)?.toInt(),
    );
  }
}
