class MatchListing {
  const MatchListing({
    required this.id,
    required this.organizerId,
    required this.title,
    required this.startsAt,
    required this.location,
    required this.maxPlayers,
    required this.status,
    required this.participantIds,
    this.neededPosition,
    this.feePerPerson,
    this.latitude,
    this.longitude,
    this.format = '5v5',
    this.audience = 'public',
  });

  final String id;
  final String organizerId;
  final String title;
  final DateTime startsAt;
  final String location;
  final int maxPlayers;
  final String status;
  final String? neededPosition;
  final String? feePerPerson;
  final double? latitude;
  final double? longitude;
  final String format;
  final String audience;
  final List<String> participantIds;

  int get joinedCount => participantIds.length;

  int get spotsLeft => (maxPlayers - joinedCount).clamp(0, maxPlayers);

  bool get isOpen =>
      status == 'open' && startsAt.isAfter(DateTime.now()) && spotsLeft > 0;

  bool isJoinedBy(String? userId) =>
      userId != null && participantIds.contains(userId);

  bool isOrganizedBy(String? userId) => userId != null && organizerId == userId;

  MatchListing copyWith({List<String>? participantIds}) {
    return MatchListing(
      id: id,
      organizerId: organizerId,
      title: title,
      startsAt: startsAt,
      location: location,
      maxPlayers: maxPlayers,
      status: status,
      participantIds: participantIds ?? this.participantIds,
      neededPosition: neededPosition,
      feePerPerson: feePerPerson,
      latitude: latitude,
      longitude: longitude,
      format: format,
      audience: audience,
    );
  }

  factory MatchListing.fromJson(Map<String, dynamic> json) {
    final nested = json['match_participants'];
    final participantIds = <String>[];
    if (nested is List) {
      for (final row in nested) {
        if (row is Map<String, dynamic>) {
          final userId = row['user_id'] as String?;
          if (userId != null) participantIds.add(userId);
        }
      }
    }

    return MatchListing(
      id: json['id'] as String,
      organizerId: json['organizer_id'] as String,
      title: json['title'] as String,
      startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
      location: json['location'] as String,
      maxPlayers: (json['max_players'] as num).toInt(),
      status: json['status'] as String? ?? 'open',
      neededPosition: json['needed_position'] as String?,
      feePerPerson: json['fee_per_person'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      format: json['format'] as String? ?? '5v5',
      audience: json['audience'] as String? ?? 'public',
      participantIds: participantIds,
    );
  }
}

const matchFormats = <String, int>{
  '5v5': 10,
  '6v6': 12,
  '7v7': 14,
  '8v8': 16,
  '11v11': 22,
};

const matchAudiences = <String, String>{
  'public': 'Genel',
  'circle': 'Kişisel çevre',
};

String formatLabel(String format) {
  final side = format.split('v').first;
  return '$side/$side';
}

class CreateMatchInput {
  const CreateMatchInput({
    required this.title,
    required this.startsAt,
    required this.location,
    this.format = '7v7',
    this.audience = 'public',
    this.neededPosition,
    this.feePerPerson,
    this.latitude,
    this.longitude,
  });

  final String title;
  final DateTime startsAt;
  final String location;
  final String format;
  final String audience;

  int get maxPlayers => matchFormats[format] ?? 14;
  final String? neededPosition;
  final String? feePerPerson;
  final double? latitude;
  final double? longitude;

  void validate() {
    final trimmedTitle = title.trim();
    if (trimmedTitle.length < 3) {
      throw ArgumentError('Başlık en az 3 karakter olmalıdır.');
    }

    final trimmedLocation = location.trim();
    if (trimmedLocation.length < 2) {
      throw ArgumentError('Konum en az 2 karakter olmalıdır.');
    }

    if (!matchFormats.containsKey(format)) {
      throw ArgumentError('Kadro biçimi geçersiz.');
    }

    if (!matchAudiences.containsKey(audience)) {
      throw ArgumentError('Etkinlik tipi geçersiz.');
    }

    if (startsAt.isBefore(
      DateTime.now().subtract(const Duration(minutes: 1)),
    )) {
      throw ArgumentError('Maç tarihi şu andan sonra olmalıdır.');
    }

    if ((latitude == null) != (longitude == null)) {
      throw ArgumentError('Enlem ve boylam birlikte seçilmelidir.');
    }

    if (latitude != null && longitude != null) {
      if (latitude! < -90 || latitude! > 90) {
        throw ArgumentError('Enlem -90 ile 90 arasında olmalıdır.');
      }
      if (longitude! < -180 || longitude! > 180) {
        throw ArgumentError('Boylam -180 ile 180 arasında olmalıdır.');
      }
    }
  }
}
