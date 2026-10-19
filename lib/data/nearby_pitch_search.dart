import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

class NearbyPitch {
  const NearbyPitch({
    required this.name,
    required this.area,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
  });

  final String name;
  final String area;
  final double latitude;
  final double longitude;
  final double distanceMeters;
}

class NearbyPitchSearch {
  NearbyPitchSearch({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _userAgent = 'halisaha_app/1.0 (com.halisahakampusu.app)';
  static const _overpassUrl = 'https://overpass-api.de/api/interpreter';

  /// Cihazın çevresindeki sahaları bulur. Önce OSM tesis etiketleri
  /// (Overpass), sonra isim araması (Nominatim). Hepsi mesafeye göre dizilir.
  Future<List<NearbyPitch>> search({
    required double latitude,
    required double longitude,
  }) async {
    final found = <NearbyPitch>[];
    Object? lastError;

    for (final radius in const [1500, 5000, 15000, 40000]) {
      try {
        final fromMap = await _overpassAround(
          latitude: latitude,
          longitude: longitude,
          radiusMeters: radius,
        );
        found.addAll(fromMap);
      } catch (error) {
        lastError = error;
      }
      if (_enoughNear(found, withinMeters: radius.toDouble())) break;
    }

    if (found.length < 8) {
      for (final query in const ['halı saha', 'halisaha', 'futbol sahası']) {
        for (final span in const [0.08, 0.22, 0.55]) {
          try {
            found.addAll(
              await _nominatim(
                query: query,
                latitude: latitude,
                longitude: longitude,
                spanDegrees: span,
              ),
            );
          } catch (error) {
            lastError = error;
          }
          if (_enoughNear(found, withinMeters: span * 111000)) break;
        }
        if (found.length >= 12) break;
      }
    }

    final merged = mergePitches(found);
    if (merged.isNotEmpty) return merged;
    if (lastError != null) {
      throw const NearbyPitchException(
        'Halı saha aramasına ulaşılamadı. Bağlantını kontrol et.',
      );
    }
    return const [];
  }

  bool _enoughNear(List<NearbyPitch> pitches, {required double withinMeters}) {
    var near = 0;
    for (final pitch in pitches) {
      if (pitch.distanceMeters <= withinMeters) near += 1;
    }
    return near >= 8;
  }

  Future<List<NearbyPitch>> _overpassAround({
    required double latitude,
    required double longitude,
    required int radiusMeters,
  }) async {
    final body = overpassQuery(
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
    );
    late final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse(_overpassUrl),
            headers: const {
              'User-Agent': _userAgent,
              'Accept': 'application/json',
              'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
            },
            body: 'data=${Uri.encodeQueryComponent(body)}',
          )
          .timeout(const Duration(seconds: 28));
    } catch (_) {
      throw const NearbyPitchException(
        'Halı saha aramasına ulaşılamadı. Bağlantını kontrol et.',
      );
    }
    if (response.statusCode != 200) {
      throw const NearbyPitchException(
        'Halı saha araması şu an yanıt vermiyor.',
      );
    }
    return pitchesFromOverpass(
      jsonDecode(response.body),
      latitude: latitude,
      longitude: longitude,
    );
  }

  Future<List<NearbyPitch>> _nominatim({
    required String query,
    required double latitude,
    required double longitude,
    required double spanDegrees,
  }) async {
    late final http.Response response;
    try {
      response = await _client
          .get(
            searchUri(
              query: query,
              latitude: latitude,
              longitude: longitude,
              spanDegrees: spanDegrees,
            ),
            headers: const {
              'User-Agent': _userAgent,
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 12));
    } catch (_) {
      throw const NearbyPitchException(
        'Halı saha aramasına ulaşılamadı. Bağlantını kontrol et.',
      );
    }
    if (response.statusCode != 200) {
      throw const NearbyPitchException(
        'Halı saha araması şu an yanıt vermiyor.',
      );
    }
    return pitchesFromNominatim(
      jsonDecode(response.body),
      latitude: latitude,
      longitude: longitude,
    );
  }

  static String overpassQuery({
    required double latitude,
    required double longitude,
    required int radiusMeters,
  }) {
    final lat = latitude.toStringAsFixed(6);
    final lon = longitude.toStringAsFixed(6);
    return '''
[out:json][timeout:25];
(
  nwr["leisure"="pitch"](around:$radiusMeters,$lat,$lon);
  nwr["leisure"="sports_centre"](around:$radiusMeters,$lat,$lon);
  nwr["leisure"="stadium"](around:$radiusMeters,$lat,$lon);
  nwr["name"~"hal[ıi] ?saha|halisaha|halısaha|futbol sahası",i](around:$radiusMeters,$lat,$lon);
);
out center tags;
''';
  }

  static Uri searchUri({
    required double latitude,
    required double longitude,
    required double spanDegrees,
    String query = 'halı saha',
  }) {
    String edge(double value) => value.toStringAsFixed(5);
    final left = longitude - spanDegrees;
    final right = longitude + spanDegrees;
    final top = (latitude + spanDegrees).clamp(-90.0, 90.0);
    final bottom = (latitude - spanDegrees).clamp(-90.0, 90.0);
    return Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': query,
      'format': 'jsonv2',
      'limit': '20',
      'addressdetails': '1',
      'accept-language': 'tr',
      'viewbox': '${edge(left)},${edge(top)},${edge(right)},${edge(bottom)}',
      'bounded': '1',
    });
  }
}

class NearbyPitchException implements Exception {
  const NearbyPitchException(this.message);

  final String message;

  @override
  String toString() => message;
}

List<NearbyPitch> pitchesFromOverpass(
  Object? json, {
  required double latitude,
  required double longitude,
}) {
  if (json is! Map) return const [];
  final elements = json['elements'];
  if (elements is! List) return const [];

  final pitches = <NearbyPitch>[];
  for (final item in elements) {
    if (item is! Map) continue;
    final tags = item['tags'];
    if (tags is! Map) continue;
    if (!_looksLikePitch(tags)) continue;

    final point = _overpassPoint(item);
    if (point == null) continue;
    final name = _tagName(tags) ?? 'Halı saha';
    pitches.add(
      NearbyPitch(
        name: name,
        area: _areaFromTags(tags),
        latitude: point.$1,
        longitude: point.$2,
        distanceMeters: distanceMeters(
          latitude,
          longitude,
          point.$1,
          point.$2,
        ),
      ),
    );
  }
  return mergePitches(pitches);
}

List<NearbyPitch> pitchesFromNominatim(
  Object? json, {
  required double latitude,
  required double longitude,
}) {
  if (json is! List) return const [];

  final pitches = <NearbyPitch>[];
  for (final item in json) {
    if (item is! Map) continue;
    final lat = double.tryParse('${item['lat']}');
    final lon = double.tryParse('${item['lon']}');
    if (lat == null || lon == null) continue;

    final name = _placeName(item);
    if (name == null) continue;

    pitches.add(
      NearbyPitch(
        name: name,
        area: _area(item['address']),
        latitude: lat,
        longitude: lon,
        distanceMeters: distanceMeters(latitude, longitude, lat, lon),
      ),
    );
  }
  return mergePitches(pitches);
}

List<NearbyPitch> mergePitches(Iterable<NearbyPitch> pitches) {
  final best = <String, NearbyPitch>{};
  for (final pitch in pitches) {
    final key =
        '${pitch.latitude.toStringAsFixed(4)},${pitch.longitude.toStringAsFixed(4)}';
    final previous = best[key];
    if (previous == null ||
        pitch.distanceMeters < previous.distanceMeters ||
        (pitch.distanceMeters == previous.distanceMeters &&
            pitch.name.length > previous.name.length)) {
      best[key] = pitch;
    }
  }
  final merged = best.values.toList()
    ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
  if (merged.length <= 20) return merged;
  return merged.sublist(0, 20);
}

(double, double)? _overpassPoint(Map<dynamic, dynamic> item) {
  final lat = item['lat'];
  final lon = item['lon'];
  if (lat is num && lon is num) return (lat.toDouble(), lon.toDouble());
  final center = item['center'];
  if (center is Map) {
    final cLat = center['lat'];
    final cLon = center['lon'];
    if (cLat is num && cLon is num) return (cLat.toDouble(), cLon.toDouble());
  }
  return null;
}

bool _looksLikePitch(Map<dynamic, dynamic> tags) {
  final sport = '${tags['sport'] ?? ''}'.toLowerCase();
  final leisure = '${tags['leisure'] ?? ''}'.toLowerCase();
  final name = '${tags['name'] ?? tags['name:tr'] ?? ''}'.toLowerCase();
  final surface = '${tags['surface'] ?? ''}'.toLowerCase();

  const rejected = {
    'tennis',
    'basketball',
    'volleyball',
    'handball',
    'athletics',
    'swimming',
    'golf',
    'skateboard',
    'beachvolleyball',
    'table_tennis',
    'hockey',
    'ice_hockey',
    'baseball',
    'rugby',
    'american_football',
  };
  for (final part in sport.split(';')) {
    if (rejected.contains(part.trim())) return false;
  }

  if (_nameLooksLikePitch(name)) return true;
  if (surface.contains('artificial') || surface.contains('tartan')) {
    if (leisure == 'pitch' || leisure == 'sports_centre') return true;
  }
  if (leisure == 'pitch') {
    return sport.isEmpty ||
        sport.contains('soccer') ||
        sport.contains('football') ||
        sport.contains('futsal') ||
        sport.contains('multi');
  }
  if (leisure == 'sports_centre' || leisure == 'stadium') {
    return sport.contains('soccer') ||
        sport.contains('football') ||
        sport.contains('futsal') ||
        _nameLooksLikePitch(name);
  }
  return false;
}

bool _nameLooksLikePitch(String name) {
  if (name.isEmpty) return false;
  return name.contains('halı saha') ||
      name.contains('hali saha') ||
      name.contains('halisaha') ||
      name.contains('halısaha') ||
      name.contains('futbol sah') ||
      name.contains('soccer') ||
      name.contains('synthetic') ||
      name.contains('astro');
}

String? _tagName(Map<dynamic, dynamic> tags) {
  for (final key in const ['name:tr', 'name', 'alt_name', 'official_name']) {
    final value = tags[key];
    if (value is String && value.trim().length >= 2) return value.trim();
  }
  return null;
}

String _areaFromTags(Map<dynamic, dynamic> tags) {
  final parts = <String>[];
  for (final key in const [
    'addr:suburb',
    'addr:neighbourhood',
    'addr:quarter',
    'addr:district',
    'addr:city',
    'addr:town',
    'addr:province',
  ]) {
    final value = tags[key];
    if (value is! String) continue;
    final text = value.trim();
    if (text.isEmpty) continue;
    if (parts.any((part) => part.toLowerCase() == text.toLowerCase())) continue;
    parts.add(text);
  }
  return parts.take(3).join(', ');
}

String? _placeName(Map<dynamic, dynamic> item) {
  final named = item['name'];
  if (named is String && named.trim().length >= 2) return named.trim();
  final display = item['display_name'];
  if (display is! String) return null;
  final first = display.split(',').first.trim();
  return first.length >= 2 ? first : null;
}

String _area(Object? address) {
  if (address is! Map) return '';
  final parts = <String>[];
  for (final key in const [
    'suburb',
    'neighbourhood',
    'quarter',
    'town',
    'city',
    'state',
  ]) {
    final value = address[key];
    if (value is! String) continue;
    final text = value.trim();
    if (text.isEmpty) continue;
    if (parts.any((part) => part.toLowerCase() == text.toLowerCase())) continue;
    parts.add(text);
  }
  return parts.take(3).join(', ');
}

double distanceMeters(
  double latitude,
  double longitude,
  double otherLatitude,
  double otherLongitude,
) {
  const earth = 6371000.0;
  final dLat = _radians(otherLatitude - latitude);
  final dLon = _radians(otherLongitude - longitude);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(latitude)) *
          math.cos(_radians(otherLatitude)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return earth * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _radians(double degrees) => degrees * math.pi / 180;

String formatDistance(double meters) {
  if (meters >= 1000) {
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }
  return '${meters.round()} m';
}
