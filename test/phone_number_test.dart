import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/utils/phone_number.dart';

void main() {
  test('Türkçe 0 ile başlayan numarayı E.164 biçimine çevirir', () {
    expect(normalizePhoneNumber('05123456789'), '+905123456789');
  });

  test('biçimlendirilmiş uluslararası numarayı korur', () {
    expect(normalizePhoneNumber('+90 (512) 345 67 89'), '+905123456789');
  });

  test('geçersiz numara için değer üretmez', () {
    expect(normalizePhoneNumber('12345'), isNull);
    expect(normalizePhoneNumber('0123456789'), isNull);
    expect(normalizePhoneNumber('1234567890123456'), isNull);
  });

  test('üretilen değer SQL telefon kontrolüyle aynı biçimdedir', () {
    final stored = RegExp(r'^\+[1-9][0-9]{9,14}$');
    const accepted = [
      '05123456789',
      '5123456789',
      '+90 (512) 345 67 89',
      '+44 1234 567890',
    ];

    for (final value in accepted) {
      expect(
        stored.hasMatch(normalizePhoneNumber(value)!),
        isTrue,
        reason: value,
      );
    }
  });
}
