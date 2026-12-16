import 'dart:async';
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
  NearbyPitchSearch({
    http.Client? client,
    this.budget = const Duration(seconds: 25),
  }) : _client = client ?? http.Client();

  final http.Client _client;

  /// Bütün aramanın toplam süresi. Dolunca o ana kadar bulunanlar döner.
  final Duration budget;

  static const _userAgent = 'halisaha_app/1.0 (com.halisahakampusu.app)';

  /// Ana Overpass sunucusu yoğunsa (429/504) bir kez yedeği denenir.
  static const _overpassUrls = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
  ];

  /// İsimle arama (regex) ağırdır; yalnızca bu yarıçapa kadar yapılır.
  static const nameSearchMaxRadius = 25000;

  /// Cihazın çevresindeki sahaları bulur. Önce OSM tesis etiketleri
  /// (Overpass), yetmezse isim araması (Nominatim). Hepsi mesafeye göre
  /// dizilir. Toplam süre [budget] ile sınırlıdır.
  Future<List<NearbyPitch>> search({
    required double latitude,
    required double longitude,
  }) async {
    final clock = Stopwatch()..start();
    bool timeLeft([Duration need = const Duration(seconds: 3)]) =>
        clock.elapsed + need < budget;

    final found = <NearbyPitch>[];
    NearbyPitchException? lastError;

    for (final radius in const [2000, 8000, 25000, 60000]) {
      if (!timeLeft()) break;
      try {
        found.addAll(
          await _overpassAround(
            latitude: latitude,
            longitude: longitude,
            radiusMeters: radius,
            remaining: budget - clock.elapsed,
          ),
        );
      } on NearbyPitchException catch (error) {
        lastError = error;
        // Küçük sorgu bile yetişmediyse daha büyüğü hiç yetişmez:
        // Overpass'ı bırakıp isim aramasına geç.
        break;
      }
      if (_enoughNear(found, withinMeters: radius.toDouble())) break;
    }

    if (found.length < 8) {
      var first = true;
      search:
      for (final query in const ['halı saha', 'futbol sahası', 'halisaha']) {
        for (final span in const [0.08, 0.35, 1.35]) {
          if (!timeLeft()) break search;
          // Nominatim kuralı: saniyede en fazla bir istek.
          if (!first) await Future<void>.delayed(const Duration(milliseconds: 1100));
          first = false;
          try {
            found.addAll(
              await _nominatim(
                query: query,
                latitude: latitude,
                longitude: longitude,
                spanDegrees: span,
              ),
            );
          } on NearbyPitchException catch (error) {
            lastError = error;
            // Bağlantı hiç yoksa diğer sorguları denemenin anlamı yok.
            if (error.kind == NearbyPitchFailure.offline) break search;
          }
          if (_enoughNear(found, withinMeters: span * 111000)) break;
        }
        if (found.length >= 12) break;
      }
    }

    final merged = mergePitches(found);
    if (merged.isNotEmpty) return merged;
    if (lastError != null) throw lastError;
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
    required Duration remaining,
  }) async {
    // Sunucuya kendi süre sınırını da söyleriz; ağır sorguyu boşuna sürdürmesin.
    final seconds = remaining.inSeconds.clamp(5, 20);
    final body = overpassQuery(
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
      timeoutSeconds: seconds,
    );
    NearbyPitchException? error;
    for (final url in _overpassUrls) {
      try {
        final response = await _client
            .post(
              Uri.parse(url),
              headers: const {
                'User-Agent': _userAgent,
                'Accept': 'application/json',
                'Content-Type':
                    'application/x-www-form-urlencoded; charset=UTF-8',
              },
              body: 'data=${Uri.encodeQueryComponent(body)}',
            )
            .timeout(Duration(seconds: seconds + 2));
        if (response.statusCode == 200) {
          return pitchesFromOverpass(
            jsonDecode(response.body),
            latitude: latitude,
            longitude: longitude,
          );
        }
        error = NearbyPitchException.fromStatus(response.statusCode);
        // Yalnızca sunucu yoğunsa yedeği dene.
        if (error.kind != NearbyPitchFailure.busy) throw error;
      } on NearbyPitchException {
        rethrow;
      } catch (e) {
        throw NearbyPitchException.fromError(e);
      }
    }
    throw error ?? NearbyPitchException.fromStatus(503);
  }

  Future<List<NearbyPitch>> _nominatim({
    required String query,
    required double latitude,
    required double longitude,
    required double spanDegrees,
  }) async {
    final http.Response response;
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
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      throw NearbyPitchException.fromError(e);
    }
    if (response.statusCode != 200) {
      throw NearbyPitchException.fromStatus(response.statusCode);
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
    int timeoutSeconds = 20,
  }) {
    final lat = latitude.toStringAsFixed(6);
    final lon = longitude.toStringAsFixed(6);
    final around = '(around:$radiusMeters,$lat,$lon)';
    // İsimle arama tüm nesneleri tarar; geniş yarıçapta sunucuyu zaman
    // aşımına sokar. Orada yalnızca etiketli tesisler aranır.
    final byName = radiusMeters <= nameSearchMaxRadius
        ? '  nwr["name"~"hal[ıi] ?saha|halisaha|halısaha|futbol sahası",i]$around;\n'
        : '';
    return '''
[out:json][timeout:$timeoutSeconds];
(
  nwr["leisure"="pitch"]$around;
  nwr["leisure"="sports_centre"]$around;
  nwr["leisure"="stadium"]$around;
$byName);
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

enum NearbyPitchFailure { offline, slow, busy, unavailable }

class NearbyPitchException implements Exception {
  const NearbyPitchException(
    this.message, {
    this.kind = NearbyPitchFailure.unavailable,
  });

  /// Ağ hatasını türüne göre ayırır: bağlantı yok mu, sunucu mu yavaş?
  factory NearbyPitchException.fromError(Object error) {
    if (error is TimeoutException) {
      return const NearbyPitchException(
        'Saha arama sunucusu geç yanıt veriyor. Biraz sonra tekrar dene.',
        kind: NearbyPitchFailure.slow,
      );
    }
    return const NearbyPitchException(
      'İnternete bağlanılamadı. Bağlantını kontrol et.',
      kind: NearbyPitchFailure.offline,
    );
  }

  factory NearbyPitchException.fromStatus(int status) {
    if (status == 429 || status == 503 || status == 504) {
      return const NearbyPitchException(
        'Saha arama servisi şu an çok yoğun. Birkaç dakika sonra tekrar dene.',
        kind: NearbyPitchFailure.busy,
      );
    }
    return const NearbyPitchException(
      'Saha araması şu an yanıt vermiyor.',
    );
  }

  final String message;
  final NearbyPitchFailure kind;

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
        distanceMeters: distanceMeters(latitude, longitude, point.$1, point.$2),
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
