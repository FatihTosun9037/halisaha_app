# Halı Saha Kampüsü

Halı saha bulma, oyuncu keşfetme ve maç planlama için Flutter uygulaması.

Kodun katmanlarını, sayfalamayı, hata metinlerini ve veritabanı güvenlik kurallarını dosya dosya anlatan rehber: [MIMARI.md](MIMARI.md).

## Gereksinimler

- Flutter SDK (`pubspec.yaml` içindeki Dart aralığı)
- Supabase projesi (Auth + Google provider + SQL şema)
- Android veya iOS cihaz / emülatör

## Çalıştırma

```powershell
flutter pub get
flutter run
```

Varsayılan Supabase URL ve publishable key `lib/supabase/supabase_config.dart` içindedir. Daha güvenli kullanım için aşağıdaki gibi yerel değerleri build-time olarak tanımlayın:

```powershell
flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_... `
  --dart-define=SUPABASE_REDIRECT_URL=io.supabase.halisaha://login-callback/
```

Flutter `.env` dosyasını otomatik yüklemez; yerel değerleri yukarıdaki `--dart-define` seçenekleriyle verin. `.env.example` yalnızca değişken adlarını gösteren şablondur ve gerçek değerler Git'e eklenmemelidir.

## Veritabanı

Yeni proje: `supabase/schema.sql` dosyasını SQL Editor’da çalıştırın.

Mevcut proje: `supabase/migrations/` altındaki migration dosyalarını tarih sırasıyla uygulayın. `20261003_restrict_profile_match_and_phone.sql` profil puanı, maç sayısı ve görselin doğrudan güncellenmesini kapatır, maç eklemeyi `create_match` fonksiyonuna bırakır ve telefon kontrolünü E.164 biçimine çeker.

Supabase Dashboard → Authentication → URL Configuration içine şu yönlendirme adreslerini ekleyin:

```
io.supabase.halisaha://login-callback/
http://localhost:5000/**
http://127.0.0.1:5000/**
```

Telefon uygulaması birinci adresi kullanır. Chrome’da denemek için:

```powershell
flutter run -d chrome --web-port=5000
```

## Kontroller

```powershell
flutter analyze
flutter test
```

## Kapsam

- Google ile giriş / çıkış (Supabase Auth) ve ilk profil kurulumu
- Açık maç ilanlarını listeleme, oluşturma, katılma ve ayrılma
- Saha arama (`fields`)
- Oyuncu keşfi (`profiles`) ve puanlama
- Maç sohbeti ve sohbet bildirimleri
- Profil görüntüleme ve düzenleme

Yerel SQLite ve e-posta/şifre kaydı kaldırıldı. Tüm uygulama verisi Supabase üzerindedir. Ayrıntı [MIMARI.md](MIMARI.md) içindedir.
