# Halı Saha Kampüsü

Kampüste halı saha maçı organize etmeyi kolaylaştıran bir mobil uygulama. Maç ilanı açabilir, eksik oyuncuyu mevkisine göre bulabilir, sahaları haritada arayabilir ve kadroyla aynı ekrandan mesajlaşabilirsin. Flutter ile yazıldı; veri, oturum ve anlık mesajlaşma Supabase üzerinde.

Android, iOS ve web (Chrome) üzerinde çalışır.

## Özellikler

**Maçlar**
- Maç ilanı oluşturma: saha, tarih, biçim (5/5, 7/7…), kontenjan, kişi başı ücret
- Kartı sağa kaydırarak maça katılma, sola kaydırarak (organizatörsen) silme
- Kadro doluluğu skorbord gibi dönen rakamlarla
- Maç detayında diziliş tahtası: oyuncuları sürükleyip mevkilere yerleştirme
- Oyuncuya davet gönderme; oyuncu kabul edene kadar kadroya girmez

**Oyuncular ve sahalar**
- Mevki ve konuma göre oyuncu keşfi
- Yakındaki sahaları konumla bulma, haritada gösterme ve yorumlama
- Birlikte oynanan maçtan sonra oyuncu puanlama

**Mesajlaşma**
- Her maçın kendi sohbeti (Supabase Realtime)
- Uygulama kapalıyken bile bildirim (Firebase Cloud Messaging)

**Hesap**
- E-posta ya da kullanıcı adı + şifre ile giriş, kayıt ve şifre sıfırlama
- Google ile giriş, ilk açılışta profil kurulumu
- Telefon numarası yalnızca aynı maçtaki oyunculara görünür

## Tasarım

- **"Derbi" paleti:** gece stadyumu laciverti, elektrik yeşili ana renk, mercan vurgu. Açık ve koyu tema cihaz ayarını izler.
- **Açılış ve giriş ekranı:** tam ekran gece maçı animasyonu. Top gökten düşer, oyuncu vurur, top ağlara gider. Dar ekranda kadraj aksiyonu takip eder; giriş ekranında sahne arka planda döngüde oynar.
- **Hareket:** kartlar sırayla kayarak gelir, basınca parmağın yönüne eğilir ve yaylanarak geri döner. Maç kartı detay sayfasına büyüyerek dönüşür. Yüklenirken çim desenli iskelet kartlar görünür. Maç oluşturulunca konfetili "GOL!" kutlaması çıkar.
- **Erişilebilirlik:** telefonda "animasyonları azalt" açıksa bütün hareketler kapanır.

## Teknolojiler

| Alan | Kullanılan |
| --- | --- |
| Arayüz | Flutter 3.47, Dart 3.13, Material 3 |
| Sunucu | Supabase: Postgres, satır güvenliği (RLS), Auth (Google), Realtime, Edge Functions |
| Bildirim | Firebase Cloud Messaging, flutter_local_notifications |
| Harita ve konum | flutter_map (OpenStreetMap), geolocator, geocoding |
| Animasyon | lottie, CustomPainter |
| Yazı tipi | Barlow, Barlow Condensed |

Durum yönetimi için ek bir paket yok. Ekranlar repository sınıflarını çağırır, repository'ler Supabase'e gider; yetki kontrolü veritabanındaki RLS politikalarındadır.

## Proje yapısı

```text
lib/
  auth/           Google girişi, oturum kapısı, profil kurulumu
  data/           Supabase repository'leri, sayfalama
  models/         Maç, oyuncu, saha, mesaj modelleri
  screens/        Sekmeler ve detay ekranları
  widgets/        Kart, liste, skorbord, animasyon bileşenleri
  notifications/  Push ve yerel bildirim
  theme/          Renk paleti, yazı tipleri, hareket süreleri
supabase/
  schema.sql      Veritabanının son hâli
  migrations/     Tarih sıralı şema değişiklikleri
  functions/      Sohbet bildirimi gönderen Edge Function
test/             Birim ve widget testleri
```

Katmanların, güvenlik kurallarının ve kritik akışların dosya dosya anlatımı: [MIMARI.md](MIMARI.md).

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

## E-posta / kullanıcı adı ile giriş

Giriş ekranı e-postayı da kullanıcı adını da kabul eder. Kullanıcı adı, `username-login` Edge Function'ında sunucu tarafında e-postaya çevrilir; istemciye hiçbir zaman e-posta dönmez ve yanlış kullanıcı adı ile yanlış şifre aynı cevabı verir.

Açmak için:

1. `supabase/migrations/20261130_username_password_login.sql` dosyasını SQL Editor'da çalıştırın. Profillere benzersiz `username` alanını, kayıtta onu dolduran tetikleyiciyi ve `is_username_available` fonksiyonunu ekler.
2. Dashboard → Authentication → Sign In / Providers → **Email** sağlayıcısını açın. "Confirm email" açık kalırsa yeni kullanıcı, e-postadaki bağlantıya tıklamadan giriş yapamaz (önerilen).
3. Kullanıcı henüz giriş yapmadığı için fonksiyon JWT doğrulaması kapalı yüklenir:

```powershell
supabase functions deploy username-login --no-verify-jwt
```

Doğrulama ve şifre sıfırlama e-postaları, yukarıdaki yönlendirme adreslerine döner; ek ayar gerekmez. Supabase'in yerleşik e-posta servisi saatlik gönderim sınırı olan bir deneme servisidir; yayına çıkmadan önce Authentication → Emails bölümünden kendi SMTP sunucunuzu tanımlayın.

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

## Lisanslar

- Açılış animasyonu [LottieFiles](https://lottiefiles.com) üzerindeki ücretsiz bir animasyondan uyarlanmıştır (Lottie Simple License); renkleri uygulamanın paletine göre değiştirildi.
- Barlow yazı tipleri SIL Open Font License ile dağıtılır (`assets/fonts/OFL.txt`).
