import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/models/lineup_slot.dart';
import 'package:halisaha_app/models/match_listing.dart';

void main() {
  test('kadro etiketi kişi sayısını Türkçe yazar', () {
    expect(formatLabel('7v7'), '7/7');
    expect(matchFormats['7v7'], 14);
    expect(matchAudiences['circle'], 'Kişisel çevre');
  });

  test('katılan oyuncular organizatörle aynı kadroda birleşir', () {
    final roster = mergeRoster(
      members: const [
        (id: 'org', label: 'Ali'),
        (id: 'p2', label: 'Berk'),
      ],
      contacts: const [
        (id: 'org', label: 'Ali'),
      ],
    );

    expect(roster.map((player) => player.id), ['org', 'p2']);
    expect(roster.last.label, 'Berk');
  });

  test('kayıtlı diziliş oyuncu adıyla birleşir', () {
    final slots = mergeLineup(
      players: const [
        (id: 'a', label: 'Ali'),
        (id: 'b', label: 'Berk'),
      ],
      saved: const [
        LineupSlot(userId: 'b', label: '', side: 'away', x: 0.2, y: 0.8),
      ],
    );

    expect(slots, hasLength(2));
    expect(slots.first.userId, 'a');
    expect(slots.first.x, -1);
    expect(slots.last.label, 'Berk');
    expect(slots.last.side, 'away');
    expect(slots.last.x, 0.2);
  });
}
