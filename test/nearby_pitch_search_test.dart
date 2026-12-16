import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:halisaha_app/data/nearby_pitch_search.dart';

void main() {
  test('halı saha sonuçlarını mesafeye göre sıralar', () {
    final pitches = pitchesFromNominatim(
      [
        {
          'lat': '41.10',
          'lon': '29.00',
          'name': 'Uzak Halı Saha',
          'address': {'suburb': 'Kadıköy', 'city': 'İstanbul'},
        },
        {
          'lat': '41.010',
          'lon': '29.000',
          'display_name': 'Yakın Halı Saha, Moda, İstanbul',
          'address': {'neighbourhood': 'Moda', 'city': 'İstanbul'},
        },
        {
          'lat': '41.010',
          'lon': '29.000',
          'name': 'Yakın Halı Saha',
          'address': {'city': 'İstanbul'},
        },
      ],
      latitude: 41.008,
      longitude: 28.998,
    );

    expect(pitches, hasLength(2));
    expect(pitches.first.name, 'Yakın Halı Saha');
    expect(pitches.first.area, 'Moda, İstanbul');
    expect(pitches.first.distanceMeters, lessThan(pitches.last.distanceMeters));
  });

  test('arama kutusu kullanıcının çevresine sabitlenir', () {
    final uri = NearbyPitchSearch.searchUri(
      latitude: 41.0,
      longitude: 29.0,
      spanDegrees: 0.1,
    );

    expect(uri.queryParameters['q'], 'halı saha');
    expect(uri.queryParameters['bounded'], '1');
    expect(uri.queryParameters['limit'], '20');
    expect(
      uri.queryParameters['viewbox'],
      '28.90000,41.10000,29.10000,40.90000',
    );
  });

  test('geniş arama kutusu Kırkağaç gibi kırsal bölgeleri kapsar', () {
    final uri = NearbyPitchSearch.searchUri(
      latitude: 39.106,
      longitude: 27.668,
      spanDegrees: 1.35,
    );

    expect(uri.queryParameters['bounded'], '1');
    expect(
      uri.queryParameters['viewbox'],
      '26.31800,40.45600,29.01800,37.75600',
    );
  });

  test('Overpass futbol sahasını alır, tenis kortunu eler', () {
    final pitches = pitchesFromOverpass(
      {
        'elements': [
          {
            'type': 'way',
            'center': {'lat': 41.0081, 'lon': 28.9981},
            'tags': {
              'leisure': 'pitch',
              'sport': 'soccer',
              'name': 'Mahalle Sahası',
            },
          },
          {
            'type': 'node',
            'lat': 41.0082,
            'lon': 28.9982,
            'tags': {
              'leisure': 'pitch',
              'sport': 'tennis',
              'name': 'Tenis Kortu',
            },
          },
          {
            'type': 'node',
            'lat': 41.00805,
            'lon': 28.99805,
            'tags': {
              'leisure': 'pitch',
              'surface': 'artificial_turf',
              'name': 'Yeşil Halı',
            },
          },
        ],
      },
      latitude: 41.008,
      longitude: 28.998,
    );

    expect(pitches.map((pitch) => pitch.name), [
      'Yeşil Halı',
      'Mahalle Sahası',
    ]);
    expect(pitches.first.distanceMeters, lessThan(pitches.last.distanceMeters));
  });

  test('aynı noktadaki kayıtlar birleşir ve en yakını öne alır', () {
    final merged = mergePitches(const [
      NearbyPitch(
        name: 'Uzak',
        area: '',
        latitude: 41.1,
        longitude: 29.0,
        distanceMeters: 12000,
      ),
      NearbyPitch(
        name: 'Yakın',
        area: 'Moda',
        latitude: 41.01,
        longitude: 29.0,
        distanceMeters: 120,
      ),
      NearbyPitch(
        name: 'Yakın Tekrar',
        area: '',
        latitude: 41.01,
        longitude: 29.0,
        distanceMeters: 125,
      ),
    ]);

    expect(merged, hasLength(2));
    expect(merged.first.name, 'Yakın');
  });

  test('geniş yarıçapta ağır isim araması yapılmaz', () {
    String query(int radius) => NearbyPitchSearch.overpassQuery(
      latitude: 41,
      longitude: 29,
      radiusMeters: radius,
    );
    expect(query(8000), contains('"name"~'));
    expect(query(60000), isNot(contains('"name"~')));
    expect(query(60000), contains('[timeout:20]'));
  });

  test('bağlantı yoksa diğer sorguları denemeden hemen vazgeçer', () async {
    var requests = 0;
    final search = NearbyPitchSearch(
      client: MockClient((request) async {
        requests++;
        throw http.ClientException('ağ yok');
      }),
    );

    await expectLater(
      search.search(latitude: 41, longitude: 29),
      throwsA(
        isA<NearbyPitchException>().having(
          (e) => e.kind,
          'kind',
          NearbyPitchFailure.offline,
        ),
      ),
    );
    // Bir Overpass + bir Nominatim denemesi; büyük yarıçaplara geçilmez.
    expect(requests, 2);
  });

  test('Overpass yoğunsa yedek sunucuyu dener, sonra isim aramasına geçer', () async {
    final hosts = <String>[];
    final search = NearbyPitchSearch(
      client: MockClient((request) async {
        hosts.add(request.url.host);
        if (request.url.host.contains('nominatim')) {
          throw http.ClientException('ağ yok');
        }
        return http.Response('Too Many Requests', 429);
      }),
    );

    await expectLater(
      search.search(latitude: 41, longitude: 29),
      throwsA(isA<NearbyPitchException>()),
    );
    expect(hosts, [
      'overpass-api.de',
      'overpass.private.coffee',
      'nominatim.openstreetmap.org',
    ]);
  });
}
