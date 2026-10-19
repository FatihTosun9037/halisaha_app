class FieldVenue {
  const FieldVenue({
    required this.id,
    required this.name,
    required this.location,
    required this.rating,
    required this.hourlyFee,
    required this.isOpen,
    this.latitude,
    this.longitude,
    this.distanceMeters,
  });

  final String id;
  final String name;
  final String location;
  final double rating;
  final String hourlyFee;
  final bool isOpen;
  final double? latitude;
  final double? longitude;
  final double? distanceMeters;

  FieldVenue copyWith({double? rating}) {
    return FieldVenue(
      id: id,
      name: name,
      location: location,
      rating: rating ?? this.rating,
      hourlyFee: hourlyFee,
      isOpen: isOpen,
      latitude: latitude,
      longitude: longitude,
      distanceMeters: distanceMeters,
    );
  }

  factory FieldVenue.fromJson(Map<String, dynamic> json) {
    return FieldVenue(
      id: json['id'] as String,
      name: json['name'] as String,
      location: json['location'] as String,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      hourlyFee: json['hourly_fee'] as String? ?? 'Belirtilmedi',
      isOpen: json['is_open'] as bool? ?? true,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      distanceMeters: (json['distance_m'] as num?)?.toDouble(),
    );
  }
}
