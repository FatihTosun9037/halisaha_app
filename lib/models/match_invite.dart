/// Oturum sahibine gelen, henüz yanıtlanmamış maç daveti.
class MatchInvite {
  const MatchInvite({
    required this.matchId,
    required this.title,
    required this.startsAt,
    required this.location,
    required this.organizerName,
  });

  final String matchId;
  final String title;
  final DateTime startsAt;
  final String location;
  final String organizerName;

  factory MatchInvite.fromJson(Map<String, dynamic> json) {
    final organizer = (json['organizer_name'] as String?)?.trim();
    return MatchInvite(
      matchId: json['match_id'] as String,
      title: json['match_title'] as String,
      startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
      location: json['location'] as String? ?? '',
      organizerName: organizer == null || organizer.isEmpty
          ? 'Organizatör'
          : organizer,
    );
  }
}
