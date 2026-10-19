import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/models/rateable_match.dart';

void main() {
  test('puanlanabilir maç verisini ve mevcut puanı okur', () {
    final match = RateableMatch.fromJson({
      'match_id': 'm1',
      'match_title': 'Akşam maçı',
      'starts_at': '2026-10-01T17:00:00.000Z',
      'existing_rating': 4,
    });

    expect(match.matchId, 'm1');
    expect(match.title, 'Akşam maçı');
    expect(match.existingRating, 4);
  });

  test('daha önce puanlanmamış maç için mevcut puan boş kalır', () {
    final match = RateableMatch.fromJson({
      'match_id': 'm2',
      'match_title': 'Sabah maçı',
      'starts_at': '2026-10-01T17:00:00.000Z',
      'existing_rating': null,
    });

    expect(match.existingRating, isNull);
  });
}
