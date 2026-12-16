/// Kayıt ve giriş formlarının kuralları. Aynı kurallar veritabanında da
/// (`profiles_username_format`) uygulanır; istemci yalnızca erken uyarır.
library;

/// Kullanıcı adı: 3–20 karakter; küçük harf (a-z), rakam, nokta, alt çizgi.
/// Nokta ile başlayamaz ya da bitemez, iki nokta yan yana gelemez.
final _usernamePattern = RegExp(r'^[a-z0-9_][a-z0-9_.]{1,18}[a-z0-9_]$');
final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

const minPasswordLength = 8;

/// Baştaki @ ve boşlukları atar, küçük harfe çevirir.
String normalizeUsername(String raw) {
  var value = raw.trim().toLowerCase();
  if (value.startsWith('@')) value = value.substring(1);
  return value;
}

/// Giriş alanına yazılan şey e-posta mı? Değilse kullanıcı adı sayılır.
bool looksLikeEmail(String raw) => raw.trim().contains('@') &&
    !raw.trim().startsWith('@');

String? validateDisplayName(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.length < 2) return 'Adını yaz (en az 2 karakter).';
  if (value.length > 80) return 'En fazla 80 karakter olabilir.';
  return null;
}

String? validateUsername(String? raw) {
  final value = normalizeUsername(raw ?? '');
  if (value.isEmpty) return 'Bir kullanıcı adı seç.';
  if (value.length < 3) return 'En az 3 karakter olmalı.';
  if (value.length > 20) return 'En fazla 20 karakter olabilir.';
  if (!_usernamePattern.hasMatch(value) || value.contains('..')) {
    return 'Yalnızca a-z, rakam, nokta ve alt çizgi. '
        'Nokta başta, sonda ya da yan yana olamaz.';
  }
  return null;
}

String? validateEmail(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return 'E-posta adresini yaz.';
  if (!_emailPattern.hasMatch(value)) return 'Geçerli bir e-posta yaz.';
  return null;
}

String? validateIdentifier(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return 'E-posta ya da kullanıcı adını yaz.';
  return looksLikeEmail(value) ? validateEmail(value) : validateUsername(value);
}

String? validatePassword(String? raw) {
  final value = raw ?? '';
  if (value.length < minPasswordLength) {
    return 'En az $minPasswordLength karakter olmalı.';
  }
  if (!RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü]').hasMatch(value) ||
      !RegExp(r'\d').hasMatch(value)) {
    return 'En az bir harf ve bir rakam içermeli.';
  }
  return null;
}

/// Şifre gücü 0–4: uzunluk, büyük/küçük harf, rakam ve sembol çeşitliliği.
int passwordStrength(String value) {
  if (value.isEmpty) return 0;
  var score = 0;
  if (value.length >= minPasswordLength) score++;
  if (value.length >= 12) score++;
  final hasLower = RegExp(r'[a-zçğıöşü]').hasMatch(value);
  final hasUpper = RegExp(r'[A-ZÇĞİÖŞÜ]').hasMatch(value);
  final hasDigit = RegExp(r'\d').hasMatch(value);
  final hasSymbol = RegExp(r'[^A-Za-z0-9ÇĞİÖŞÜçğıöşü]').hasMatch(value);
  final variety = [hasLower, hasUpper, hasDigit, hasSymbol].where((e) => e)
      .length;
  if (variety >= 3) score++;
  if (variety == 4) score++;
  // Kısa şifre ne kadar çeşitli olursa olsun "zayıf"tan öteye geçmez.
  if (value.length < minPasswordLength) score = score.clamp(0, 1);
  return score.clamp(0, 4);
}

const passwordStrengthLabels = ['Çok zayıf', 'Zayıf', 'Orta', 'İyi', 'Güçlü'];
