import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/utils/credentials.dart';

void main() {
  group('kullanıcı adı', () {
    test('baştaki @ ve büyük harf temizlenir', () {
      expect(normalizeUsername('  @Fatih.Tosun '), 'fatih.tosun');
    });

    test('geçerli adlar kabul edilir', () {
      for (final name in ['ali', 'fatih_99', 'f.tosun', 'a_b.c_d']) {
        expect(validateUsername(name), isNull, reason: name);
      }
    });

    test('kurala uymayanlar reddedilir', () {
      for (final name in [
        'ab',
        '.fatih',
        'fatih.',
        'fa..tih',
        'fatih tosun',
        'şahin',
        'a' * 21,
      ]) {
        expect(validateUsername(name), isNotNull, reason: name);
      }
    });
  });

  test('giriş alanı e-postayı ve kullanıcı adını ayırır', () {
    expect(looksLikeEmail('fatih@ornek.com'), isTrue);
    expect(looksLikeEmail('@fatih'), isFalse);
    expect(looksLikeEmail('fatih'), isFalse);
    expect(validateIdentifier('fatih@ornek'), isNotNull);
    expect(validateIdentifier('fatih@ornek.com'), isNull);
    expect(validateIdentifier('@fatih'), isNull);
  });

  test('şifre en az 8 karakter, harf ve rakam ister', () {
    expect(validatePassword('kisa1'), isNotNull);
    expect(validatePassword('sadeceharf'), isNotNull);
    expect(validatePassword('12345678'), isNotNull);
    expect(validatePassword('golatan10'), isNull);
  });

  test('şifre gücü çeşitlilik ve uzunlukla artar', () {
    expect(passwordStrength(''), 0);
    expect(passwordStrength('Ab1!'), lessThanOrEqualTo(1));
    expect(passwordStrength('golatan10'), 1);
    expect(passwordStrength('GolAtan10'), 2);
    expect(passwordStrength('GolAtan10!xyz'), 4);
  });
}
