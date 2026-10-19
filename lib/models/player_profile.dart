import 'player_position.dart';

class PlayerProfile {
  const PlayerProfile({
    required this.id,
    required this.displayName,
    this.avatarUrl,
    this.phoneNumber,
    this.phoneVisibility = 'match',
    this.location,
    this.position,
    this.matchesPlayed = 0,
    this.rating = 0,
    this.isDiscoverable = false,
  });

  final String id;
  final String displayName;
  final String? avatarUrl;
  final String? phoneNumber;
  final String phoneVisibility;
  final String? location;
  final String? position;
  final int matchesPlayed;
  final double rating;
  final bool isDiscoverable;

  /// Girişten sonra ana sayfaya geçmek için ad, mevki ve telefon gerekir.
  bool get isReadyForApp {
    final phone = phoneNumber?.trim() ?? '';
    return displayName.trim().length >= 2 &&
        isPlayerPosition(position) &&
        phone.isNotEmpty;
  }

  /// Yalnızca doldurulmuş bilgiler. Boş mevki, konum ve sıfır puan kartta yer kaplamaz.
  List<String> get visibleFacts {
    final facts = <String>[];
    final positionText = position?.trim();
    final locationText = location?.trim();
    if (positionText != null && positionText.isNotEmpty) {
      facts.add(positionText);
    }
    if (locationText != null && locationText.isNotEmpty) {
      facts.add(locationText);
    }
    if (matchesPlayed > 0) facts.add('$matchesPlayed maç');
    if (rating > 0) facts.add('${rating.toStringAsFixed(1)} puan');
    return facts;
  }

  PlayerProfile copyWith({
    String? phoneNumber,
    String? phoneVisibility,
    bool? isDiscoverable,
  }) {
    return PlayerProfile(
      id: id,
      displayName: displayName,
      avatarUrl: avatarUrl,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      phoneVisibility: phoneVisibility ?? this.phoneVisibility,
      location: location,
      position: position,
      matchesPlayed: matchesPlayed,
      rating: rating,
      isDiscoverable: isDiscoverable ?? this.isDiscoverable,
    );
  }

  factory PlayerProfile.fromJson(Map<String, dynamic> json) {
    return PlayerProfile(
      id: json['id'] as String,
      displayName: json['display_name'] as String? ?? 'Oyuncu',
      avatarUrl: json['avatar_url'] as String?,
      phoneNumber: json['phone_number'] as String?,
      location: json['location'] as String?,
      position: json['position'] as String?,
      matchesPlayed: (json['matches_played'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      isDiscoverable: json['is_discoverable'] as bool? ?? false,
    );
  }
}
