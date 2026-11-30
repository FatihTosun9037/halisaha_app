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

`20261105_consent_invites_and_hardening.sql` uygulamanın yeni sürümüyle birlikte çalıştırılmalıdır:

- Organizatör oyuncuyu doğrudan kadroya ekleyemez, davet gönderir. Oyuncu ana sayfadaki **Maç davetlerin** bölümünden kabul edene kadar katılımcı sayılmaz ve telefonu görünmez. Eski `add_match_player` fonksiyonu kaldırılır.
- Telefonla davette eşleşen hesap organizatöre gösterilmez.
- Organizatör maçta kapasite, biçim, tarih ve kitleyi değiştiremez; iptal edilen maç yeniden açılamaz.
- `create_match` tarihi ve alanları sunucuda doğrular.
- Cihaz jetonu `register_device_token` ile son giriş yapan kullanıcıya bağlanır; çıkışta silinir.

`schema.sql` bu migration dahil son durumu içerir. Yeni migration eklerken onu da güncelleyin.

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

## Kapalı uygulamaya bildirim (FCM)

`supabase/functions/send-chat-push` uç fonksiyonu yalnızca gizli bir header ile çağrılabilir:

```powershell
supabase secrets set CHAT_PUSH_WEBHOOK_SECRET=<uzun-rastgele-metin>
supabase secrets set FIREBASE_SERVICE_ACCOUNT="$(Get-Content firebase-service-account.json -Raw)"
supabase functions deploy send-chat-push
```

Dashboard → Database → Webhooks: `chat_notifications` tablosunda **INSERT** için webhook oluşturun, hedef olarak bu fonksiyonu seçin ve HTTP header olarak `x-webhook-secret: <aynı metin>` ekleyin. Header olmayan istekler 401 alır.

## Yayın derlemesi (Android)

`android/key.properties.example` dosyasını `android/key.properties` olarak kopyalayıp kendi upload anahtarınızla doldurun. Dosya yoksa release derlemesi debug anahtarıyla imzalanır ve Play Store bunu kabul etmez. `key.properties` ve `.jks` dosyaları Git'e eklenmez.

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
