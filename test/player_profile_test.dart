import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/models/player_profile.dart';

void main() {
  test('boş mevki, konum ve sıfır puan kartta görünmez', () {
    const empty = PlayerProfile(id: '1', displayName: 'Fatih Tosun');
    expect(empty.visibleFacts, isEmpty);

    const filled = PlayerProfile(
      id: '2',
      displayName: 'Fatih Tosun',
      position: 'Kale',
      location: 'Kampüs',
      matchesPlayed: 3,
      rating: 4.5,
    );
    expect(filled.visibleFacts, ['Kale', 'Kampüs', '3 maç', '4.5 puan']);
  });

  test('ana sayfa için mevki listeden ve telefon dolu olmalı', () {
    const incomplete = PlayerProfile(
      id: '1',
      displayName: 'Fatih Tosun',
      position: 'Kaleci',
      phoneNumber: '+905321112233',
    );
    expect(incomplete.isReadyForApp, isFalse);

    const ready = PlayerProfile(
      id: '2',
      displayName: 'Fatih Tosun',
      position: 'Orta saha',
      phoneNumber: '+905321112233',
    );
    expect(ready.isReadyForApp, isTrue);
  });

  test('aramada görünme kapalı gelir ve kayıttan okunur', () {
    const profile = PlayerProfile(id: '1', displayName: 'Fatih Tosun');
    expect(profile.isDiscoverable, isFalse);

    final listed = PlayerProfile.fromJson({
      'id': '2',
      'display_name': 'Ayşe',
      'is_discoverable': true,
    });
    expect(listed.isDiscoverable, isTrue);
  });
}
