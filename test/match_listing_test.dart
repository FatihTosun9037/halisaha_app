import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/models/match_listing.dart';
import 'package:halisaha_app/utils/date_format.dart';

void main() {
  group('MatchListing', () {
    MatchListing listing({
      int maxPlayers = 10,
      List<String> participants = const ['a', 'b'],
      String status = 'open',
      DateTime? startsAt,
    }) {
      return MatchListing(
        id: 'm1',
        organizerId: 'a',
        title: 'Akşam maçı',
        startsAt: startsAt ?? DateTime.now().add(const Duration(hours: 2)),
        location: 'Merkez Kampüs',
        maxPlayers: maxPlayers,
        status: status,
        participantIds: participants,
      );
    }

    test('açık yer sayısını hesaplar', () {
      expect(listing().spotsLeft, 8);
      expect(listing(maxPlayers: 2).spotsLeft, 0);
    });

    test('katılım ve organizatör kontrolü', () {
      final match = listing();
      expect(match.isJoinedBy('b'), isTrue);
      expect(match.isJoinedBy('z'), isFalse);
      expect(match.isOrganizedBy('a'), isTrue);
      expect(match.isOpen, isTrue);
    });

    test('iptal veya dolu maç kapalıdır', () {
      expect(listing(status: 'cancelled').isOpen, isFalse);
      expect(listing(maxPlayers: 2).isOpen, isFalse);
      expect(
        listing(startsAt: DateTime.now().subtract(const Duration(minutes: 1)))
            .isOpen,
        isFalse,
      );
    });

    test('JSON içinden katılımcıları okur', () {
      final match = MatchListing.fromJson({
        'id': 'm1',
        'organizer_id': 'a',
        'title': 'Akşam maçı',
        'starts_at': '2026-10-01T17:00:00.000Z',
        'location': 'Merkez Kampüs',
        'max_players': 10,
        'status': 'open',
        'needed_position': 'Kaleci',
        'fee_per_person': '150 TL',
        'match_participants': [
          {'user_id': 'a'},
          {'user_id': 'b'},
        ],
      });

      expect(match.participantIds, ['a', 'b']);
      expect(match.neededPosition, 'Kaleci');
      expect(match.spotsLeft, 8);
    });
  });

  test('maç tarihini kısa Türkçe biçimde yazar', () {
    expect(formatMatchDate(DateTime(2026, 10, 1, 20, 5)), '1 Eki 2026  20:05');
  });
}
