import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/models/match_invite.dart';

void main() {
  test('davet satırını okur', () {
    final invite = MatchInvite.fromJson({
      'match_id': 'm1',
      'match_title': 'Perşembe maçı',
      'starts_at': '2026-11-12T17:00:00.000Z',
      'location': 'Merkez Kampüs',
      'organizer_name': 'Ali',
    });

    expect(invite.matchId, 'm1');
    expect(invite.title, 'Perşembe maçı');
    expect(invite.location, 'Merkez Kampüs');
    expect(invite.organizerName, 'Ali');
  });

  test('organizatör adı yoksa genel ad kullanılır', () {
    final invite = MatchInvite.fromJson({
      'match_id': 'm2',
      'match_title': 'Maç',
      'starts_at': '2026-11-12T17:00:00.000Z',
      'location': null,
      'organizer_name': '  ',
    });

    expect(invite.organizerName, 'Organizatör');
    expect(invite.location, '');
  });
}
