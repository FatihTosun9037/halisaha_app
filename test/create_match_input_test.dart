import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/models/match_listing.dart';

void main() {
  group('CreateMatchInput', () {
    test('başlık ve tarih kontrolü yapar', () {
      expect(
        () => CreateMatchInput(
          title: 'ab',
          startsAt: DateTime.now().add(const Duration(hours: 1)),
          location: 'Merkez Kampüs',
        ).validate(),
        throwsA(isA<ArgumentError>()),
      );

      expect(
        () => CreateMatchInput(
          title: 'Akşam maçı',
          startsAt: DateTime.now().subtract(const Duration(minutes: 5)),
          location: 'Merkez Kampüs',
        ).validate(),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('geçerli inputi kabul eder', () {
      final input = CreateMatchInput(
        title: 'Akşam maçı',
        startsAt: DateTime.now().add(const Duration(hours: 2)),
        location: 'Merkez Kampüs',
        format: '5v5',
        neededPosition: 'Forvet',
        feePerPerson: '150 TL',
      );

      expect(() => input.validate(), returnsNormally);
    });
  });
}
