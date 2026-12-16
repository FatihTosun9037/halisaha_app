# Halı Saha Kampüsü — Mimari Rehber

Bu rehber, projeyi ilk kez açan birinin kodu satır satır dolaşmadan katmanları, akışları ve güvenlik kurallarını anlayabilmesi için yazıldı. Anlatım, `lib/` ve `supabase/` içindeki gerçek dosyalara dayanır.

Kısa çalıştırma adımları `README.md` içindedir. Bu dosya o adımların arkasındaki mimariyi anlatır.

## 1. Mimari genel bakış

Uygulama iki parçadır:

- **Flutter istemcisi.** Ekranları çizer, kullanıcının oturumunu tutar, Supabase’e istek atar.
- **Supabase.** Postgres veritabanı, Google ile oturum (Auth), satır güvenliği (RLS) ve anlık mesaj kanalı (Realtime).

Arada başka bir sunucu katmanı yoktur. Ekranlar SQL yazmaz. Her ekran bir **repository** çağırır; repository `Supabase.instance.client` üzerinden tablo veya fonksiyon çağırır. Supabase, isteğin içindeki JWT’den `auth.uid()` üretir ve satır politikasına göre izin verir ya da reddeder.

```text
Ekran  →  Repository  →  Supabase istemcisi  →  Postgres + RLS
                ↑
           Model (fromJson)
```

Durum yönetimi için Riverpod, Bloc veya `go_router` yoktur. Alt sekmeler `MotionPages` ile canlı tutulur, diğer sayfalar `Navigator.push` ve `MaterialPageRoute` ile açılır. Oturum değişimini `auth.onAuthStateChange` akışı dinler. Tema `ThemeMode.system` ile cihazın açık veya koyu seçimine uyar.

### Oturum nasıl taşınır

1. `SupabaseConfig.initialize()` istemciyi URL ve publishable key ile açar.
2. Google girişi bir oturum (session) üretir. Oturum cihazda Supabase eklentisinin deposunda kalır.
3. Sonraki her istek bu oturumun JWT’sini taşır.
4. Veritabanı “bu satır bu kullanıcıya mı ait?” sorusunu `auth.uid()` ile cevaplar. İstemcinin gönderdiği `user_id` tek başına kanıt sayılmaz; politikalar ve tetikleyiciler bunu sunucuda bir daha kontrol eder.

Publishable key gizlenmesi gereken bir servis anahtarı değildir. Asıl sınır, veritabanındaki RLS ve sütun yetkileridir. Yerel override için `--dart-define=SUPABASE_URL` ve `SUPABASE_PUBLISHABLE_KEY` kullanılır. Değerler `lib/supabase/supabase_config.dart` içindedir.

### Açılış sırası

`main()` önce Flutter bağını kurar, ardından `ChatPush.prepare()` ile (yapılandırılmışsa) Firebase’i hazırlar ve `runApp` çağırır. Supabase bu satırda beklenmez. Böylece ilk kare, ağ cevabını beklemeden ekrana gelir.

`HalisahaApp._boot` şunları birlikte yürütür ve bir `ValueNotifier<double>` ile açılış çubuğunu besler:

- İlk kare çizilince ilerleme `0,36`.
- `SupabaseConfig.initialize()` bitince `0,80`. Zaman aşımı 8 saniyedir.
- `SplashScreen` intro animasyonu yaklaşık 4,6 saniye. Animasyon, ilk karenin gerçekten çizildiği andan sonra biter.
- İkisi de bitince ilerleme `1` olur, çubuk dolmayı gösterebilsin diye 420 ms beklenir, sonra splash kapanır.

Çubuk yüzde ve durum yazar: “Isınma turu”, “Saha hazırlanıyor”, “Kadro toplanıyor”, “Hazır, düdük çalıyor”. Supabase beklerken çubuk `0,94` üstüne çıkmaz; böylece bağlantı bitmeden yüzde 100 görünmez. `AnimatedSwitcher` 1,4 saniyede açılıştan uygulamaya geçer. Supabase 8 saniyede gelmezse ekranda “Bağlantı kurulamadı…” yazılır.

Chrome’da Flutter çizilmeden önce `web/index.html` içindeki HTML splash görünür. O katman da dönen bir işaret ve dolan bir çubuk taşır. Flutter açılınca `removeSplashFromWeb` onu siler. Eski HalSaha görseli `web/splash` altından kaldırıldı; ikonlar `assets/icon/app_icon.png` kopyasıdır.

Sonraki kapı `AuthGate`’tir:

| Durum | Ekran |
| --- | --- |
| Oturum yok | `GoogleSignInScreen` |
| Oturum var, profil eksik | `ProfileSetupScreen` |
| Ad, listeden mevki ve telefon dolu | `MainNavigation` |

Profilin hazır sayılması `PlayerProfile.isReadyForApp` içindedir. Konum bu kapıda aranmaz.

### Klasör hiyerarşisi

```text
lib/
  main.dart                 süreç girişi
  app.dart                  açılış, tema, ilk rota
  auth/                     Google girişi ve profil kapısı
  supabase/                 URL, anahtar, istemci
  data/                     Supabase çağrıları (tek yazma noktası)
  models/                   JSON ↔ Dart, saf kurallar
  screens/                  tam sayfalar
  widgets/                  kart, liste, hareket, taktik tahtası
  notifications/            yerel bildirim, varlık, push hazırlığı
  navigation/               bildirimden sohbet açmak için anahtar
  theme/                    açık ve koyu palet, sayfa geçişi
  utils/                    telefon, adres, tarih, arama metni
supabase/
  schema.sql                boş proje için tek şema
  migrations/               mevcut projeye tarih sırasıyla uygulanan SQL
  functions/send-chat-push  kapalı uygulamaya push (Firebase ister)
test/                       modeller, sayfalama, ekran ve hata metinleri
```

Katman kuralı kısadır: **ekran repository çağırır, repository Supabase çağırır, model veriyi taşır.** Widget’lar ağ bilmez. Testler repository’yi sahte sınıfla değiştirebilsin diye ekranlar isteğe bağlı repository alır.

## 2. Dosya bazlı açıklama

### Giriş ve kabuk

**`lib/main.dart`**  
Sürecin ilk satırı. Supabase’i burada bekletmez. `ChatPush.prepare()` Firebase yapılandırılmamışsa hatayı yutar ve uygulama açılmaya devam eder.

**`lib/app.dart`**  
`MaterialApp`, tema, `appNavigatorKey` ve açılış durum makinesi. Üç çocuk vardır: splash, `AuthGate`, bağlantı hatası. `navigatorKey`, bildirim tıklanınca widget ağacının derinliklerine bakmadan sohbet sayfası açmak içindir.

**`lib/screens/splash_screen.dart`**  
Tam ekran maç sahnesini (`MatchScene`) intro sayacına bağlı oynatır: sahne, yükleme ne kadar sürerse sürsün 4,6 saniyeye sığar. Top ağlara girdiği anda (`goalAt`, ilerlemenin %85'i) ismin üstünde “GOL!” belirir ve isim bir kez nabız gibi atar. Altta durum yazısı, yüzde ve `_LoadBar` vardır; çubuğun ucunda küçük bir top yuvarlanır. İsim ilk karede opak görünür; aksi halde Android’de ilk kare siyah kalıyordu. `firstFrameShown()` ilk raster kareyi bekler, widget testinde kare zamanı gelmezse 10 saniyede vazgeçer. Dışarıdan `progress` gelmezse çubuk yalnızca intro süresini izler. “Animasyonları azalt” açıksa sahne vuruş anındaki tek karede durur.

**`lib/theme/app_theme.dart`**  
`AppPalette` bir `ThemeExtension`’dır. `context.palette` ile okunur. `AppTheme.light` ve `AppTheme.dark` aynı `_build` yolundan çıkar; `app.dart` ikisini birden verir, `themeMode` sistemdir.

Açık palet kırık beyaz zemin (`#F3F6F4`) üstünde saha yeşili (`mint`, `#1B7A45`) ve amber (`gold`, `#C5922A`) kullanır. Koyu palet kömür zemin (`#0C1210`) üstünde neon yeşil (`#3DDC84`) ve amber (`#E4C36A`) kullanır. Düğme yazısı açık temada beyaz, koyu temada koyu yeşildir (`onMint`). Seçili sekme iki temada da yeşildir.

Android, Windows ve Linux’ta sayfa geçişi `SoftFadeSlideTransitionsBuilder` (kısa kayma + solma). iOS ve macOS Cupertino geçişinde kalır. `material.dart` bu sınıfı dışa vermediği için Cupertino import’u ayrıdır. Eski `AppColors` sınıfı yoktur.

**`lib/navigation/app_navigator.dart`**  
Tek bir `GlobalKey<NavigatorState>`. Bildirim tıklaması, o an hangi ekranın `BuildContext`’ine sahip olunduğunu bilmeden `push` yapabilsin diye vardır.

### Oturum

**`lib/supabase/supabase_config.dart`**  
URL, publishable key ve dönüş adresi. Dönüş adresi sabit şemadır: `io.supabase.halisaha://login-callback/`. Paket kimliği (`com.halisahakampusu.app`) değişse de bu şema değişmez. `initialize()` istemciyi bir kez kurar.

**`lib/auth/supabase_auth_service.dart`**  
Google girişi, e-posta/kullanıcı adı ile şifreli giriş, kayıt ve şifre sıfırlama. Supabase hataları `AuthFailure` ile Türkçe mesaja çevrilir. Google tarafında: Android ve iOS’ta Supabase, Google’ı dış Chrome sekmesine zorlar; o sekme uygulama tarafından kapanmaz. Bu yüzden mobil yol `getOAuthSignInUrl` + `FlutterWebAuth2.authenticate` + `getSessionFromUrl` kullanır. Auth sekmesi dönüş adresini alınca kapanır. Kullanıcı vazgeçerse `PlatformException` kodu `CANCELED` olur ve hata gösterilmez. Masaüstü hâlâ `signInWithOAuth` ile dış tarayıcı açar. `signOut()` yalnızca oturumu siler; profil satırını silmez.

**`lib/auth/google_sign_in_screen.dart`**  
Giriş yapılmamış kullanıcının gördüğü ekran. Arkada maç sahnesi (`MatchScene`) 8,2 saniyelik turla döner; önde buzlu cam panelde "Giriş yap / Kayıt ol" geçişi vardır. İki form `AnimatedCrossFade` ile hep ağaçta durur; böylece hızlı gidip gelmede aynı `GlobalKey` iki kez kurulmaz. Giriş alanı e-postayı ve kullanıcı adını kabul eder. Kayıtta kullanıcı adı yazılırken 450 ms bekleyip `is_username_available` sorulur; geç gelen eski cevaplar atılır. Hata gelince panel kısa bir an sallanır. "Şifremi unuttum" alt sayfası adres kayıtlı olmasa da aynı mesajı verir. En altta Google düğmesi durur.

**`lib/auth/new_password_screen.dart`**  
Şifre sıfırlama bağlantısıyla gelen kullanıcının yeni şifre belirlediği ekran. `AuthGate`, `passwordRecovery` olayını görünce bunu açar.

**`lib/utils/credentials.dart`**  
Kullanıcı adı, e-posta ve şifre kuralları ile şifre gücü puanı (0–4). Kullanıcı adı kuralı veritabanındaki `profiles_username_format` ile aynıdır; istemci yalnızca erken uyarır.

**`supabase/functions/username-login`**  
Kullanıcı adını service role ile e-postaya çevirir, girişi sunucuda yapar ve yalnızca oturum jetonlarını döner. Kullanıcı yoksa da sahte bir giriş denemesi yapar; böylece cevap süresinden hangi adın kayıtlı olduğu anlaşılmaz.

**`lib/auth/auth_gate.dart`**  
`onAuthStateChange` dinler. Oturum yoksa giriş, şifre kurtarma oturumuysa `NewPasswordScreen`, değilse `ProfileSetupGate`.

**`lib/auth/profile_setup_gate.dart`**  
`ProfileRepository.fetchCurrent()` ile profili çeker. Yüklenemezse yeniden dene ve çıkış sunar. `isReadyForApp` yanlışsa kurulum ekranı, doğruysa `MainNavigation`.

### Sekmeler ve ekranlar

**`lib/screens/main_navigation.dart`**  
Beş sekme: Ana Sayfa (`DashboardScreen`), Rezervasyon (`HomeScreen`, açık maç ilanları), Sahalar (`FieldSearchScreen`), Takımlar (`PlayerExploreScreen`, oyuncu listesi) ve Profil. Gövde `MotionPages`’tir. Ziyaret edilen sayfa `GlobalKey` ile canlı kalır; geçişte alttaki sayfa silinmeden `Offstage` ile durur. Hareketler sırayla `rise`, `sweep`, `drift`, `pop`, `rise`. Alt çubuk `MotionNavBar`: kayan hap ve seçilince zıplayan ikon. `_visited` kümesi `{0}` ile başlar. Diğer sekmeler ilk kez seçilince kurulur.

Aynı dosya sohbet bildirimlerinin dinleyicisidir. Realtime eklemesini dinler, rozeti artırır, uygulama öndeyken SnackBar, arka plandayken yerel bildirim gösterir. Kullanıcı o maçın sohbetindeyse (`ChatPresence.matchId`) bildirimi okundu yapar ve saymaz.

**`lib/screens/home_screen.dart`**  
Açık ve henüz başlamamış maçları `MatchRepository.listOpenMatches` ile sayfalar. Aşağı çekince listeyi baştan alır, sona gelince sonraki sayfayı ekler. Karttan detaya, ekle düğmesinden maç oluşturma ekranına gider.

**`lib/screens/create_match_screen.dart`**  
Başlık “Etkinlik oluştur”. Kadro biçimi 5/5, 6/6, 7/7, 8/8 veya 11/11’dir. Kontenjan biçimden türer (10, 12, 14, 16, 22); kullanıcı serbest sayı yazmaz. Etkinlik tipi Genel veya Kişisel çevredir. İsteğe bağlı aranan mevki ve kişi başı ücret vardır. Konum yazılabilir, kayıtlı sahadan seçilebilir, haritadan işaretlenebilir veya “En yakın sahayı seç” ile bulunabilir. Yakın saha araması `nearest_fields` RPC’sini çağırmaz. `NearbyPitchSearch`, cihaz konumunun çevresinde OpenStreetMap Nominatim’de “halı saha” adlı yerleri daralan kutularda (0,06 / 0,18 / 0,45 derece) arar ve mesafeye göre dizer. Kayıt 10 argümanlı `create_match` RPC’sine gider. Eski 8 argümanlı overload yaşayan istemciler için durur.

**`lib/screens/select_match_location_screen.dart`**  
OpenStreetMap karosu üzerinde nokta seçer. İstemci kimliği `com.halisahakampusu.app`.

**`lib/screens/match_detail_screen.dart`**  
Maçın zamanı, kadro biçimi, etkinlik tipi, kontenjanı, haritası ve katılımcıları. “Katıl” ve “Ayrıl” repository’ye gider. Organizatörün ayrılma düğmesi kapalıdır. Sohbet düğmesi yalnız katılımcıya veya organizatöre görünür. Telefon listesi `get_match_contacts` ile gelir; üye olmayan bu listeyi alamaz. Görünürlük gizli, yalnız organizatör veya maçtakiler olabilir.

Organizatör açık ilanda boş mevki için Keşfet oyuncu listesinden oyuncu davet eder (`invite_match_player`). Oyuncu ana sayfadaki **Maç davetlerin** bölümünden kabul eder (`accept_match_invite`) ya da reddeder (`decline_match_invite`); kabul edene kadar katılımcı sayılmaz ve telefonu kimseye açılmaz. Organizatör kendisi dışındakini kadrodan çıkarır (`remove_match_player`). Rehberden seçilen numara `invite_player_by_phone` ile davet olur. Rehberin tamamı yüklenmez; `flutter_native_contact_picker` tek numara seçtirir.

Diziliş `LineupBoard` üzerindedir. Biçime göre iki takımlık pozisyon şablonu vardır. Organizatör oyuncuyu belirtecin üstüne bırakır. Dolu yere bırakmak iki oyuncuyu değiştirir. Yerde olmayan oyuncu yerel olarak `x = -1`, `y = -1` durur ve veritabanına yazılmaz; belirteçten alınca satır silinir. `match_lineup` kontrolü koordinatı 0 ile 1 arasında ister. Sahanın altında herkes “Kaleci: Ali” veya “Boş” listesini okur.

**`lib/screens/match_chat_screen.dart`**  
Açılınca `ChatPresence.matchId` set edilir, kapanınca temizlenir ve o maçın bildirimleri okundu olur. Mesajlar sunucudan yeniden eskiye istenir, ekranda eskiden yeniye çevrilir. “Daha eski mesajlar” ofseti canlı listenin uzunluğu değildir; `_serverCount` sunucudan gelen sayfa boylarını toplar. Realtime ile araya giren yeni mesaj, eski sayfanın ofsetini kaydırmaz.

**`lib/screens/field_search_screen.dart`**  
Saha adı veya konumuna göre arar. Yazarken 300 ms bekler, sonra sorguyu değiştirir. Sonuçlar sayfalanır. Kart `sweep` hareketiyle girer. Satır saha detayına gider.

**`lib/screens/field_detail_screen.dart`**  
Saatlik ücret, açık/kapalı hali, 1–5 puan ve yorum. Yorum 3–400 karakterdir. Kayıt `submit_field_review` ile gider. Dönüşte güncel ortalama `FieldVenue` olarak geri verilir. Doğrudan `fields` yazılmaz.

**`lib/screens/player_explore_screen.dart`**  
Oyuncu listesi. Yalnız `is_discoverable` açık olanlar ve arayanın kendisi hariç gelir. Mevki açılır listeden, konum metinden süzülür. Filtre değişince liste baştan kurulur. Eksik profillerin sona gelmesi istemcide sıralanmaz; `list_players` fonksiyonu bunu yapar. Kartta boş alanlar `visibleFacts` ile gizlenir. Geçmiş ortak maç varsa 1–5 puan verilir. Organizatör bu ekranı bir maçtan açtıysa kartın yanında “Ekle” vardır. “Beni bulabilsinler” anahtarı `setDiscoverable` çağırır. Liste boşsa metin, anahtarın kapalı olduğunu söyler.

**`lib/screens/profile_screen.dart`**  
Kendi profilini gösterir ve düzenler. Çıkış yalnız buradadır. Mevki yine listedendir. Konum boş bırakılabilir. Telefon görünürlüğü Gizli, Yalnız organizatör veya Maçtakiler olabilir. Varsayılan maçtakilerdir. “Beni bulabilsinler” anahtarı `profiles.is_discoverable` yazar. Kartlar `drift` ve `pop` ile girer.

**`lib/screens/profile_setup_screen.dart`**  
İlk kayıt formu. Metin: ad, isteğe bağlı konum, zorunlu mevki, zorunlu telefon. Kaydet `updateCurrent` çağırır; kapı profili yeniden okuyup hazırsa ana sayfaya bırakır.

**`lib/screens/chat_notifications_screen.dart`**  
Son 40 sohbet bildirimini listeler. Satır ilgili sohbeti açar ve o maçı okundu işaretler. “Okundu” hepsini kapatır.

### Veri katmanı

Bütün Supabase çağrıları `lib/data/` altındadır. Her metot `guardRepositoryCall` ile sarılır. Ekranlar ham `PostgrestException` görmez.

**`repository_exception.dart`**  
Hata sözleşmesi. Ayrıntısı 3. bölümde.

**`list_page.dart`**  
Sayfa sözleşmesi. `pageSize = 20`. `PagedSnapshot` bir listenin yükleniyor, daha fazla var, hata ve nesil (`generation`) durumunu tutar. Nesil, yavaş bir cevabın yeni aramayı ezmesini engeller.

**`match_repository.dart`**  
Açık maç listesi, `create_match` (biçim ve kitle ile), katıl, ayrıl, organizatörün ilanı silmesi, telefonla davet, kadroya oyuncu ekleme ve çıkarma, diziliş okuma, yazma ve silme. Katılmadan ve oluşturmadan önce `profile_contacts` satırı aranır. Ana sayfa sorgusu `status = open` ve `starts_at > now` kullanır. Kişisel çevre ilanları, davet politikası kurulmadan listede görünmez.

**`nearby_pitch_search.dart`**  
Nominatim araması. Kullanıcı aracısı `halisaha_app/1.0 (com.halisahakampusu.app)`. Sonuç `NearbyPitch` olur. Bu dosya Supabase çağırmaz.

**`field_repository.dart`**  
`fields` tablosunu okur. Arama metni `fieldSearchOrFilter` ile `or` filtresine döner. Yorumları `field_reviews` üzerinden okur, yazmayı `submit_field_review` ile yapar. `nearbyFields` hâlâ `nearest_fields` RPC’sini sarar; etkinlik ekranındaki yakın saha düğmesi bu metodu çağırmaz.

**`profile_repository.dart`**  
Kendi profilini (telefon ve görünürlükle birlikte) okur, profil yoksa bir kez yeniden oluşturmayı dener, oyuncu sayfalar, maç katılımcı telefonları, puanlanabilir maçlar, puan gönderimi ve profil güncellemesi. Güncelleme adı, mevkiyi, telefonu ve `visibility` değerini doğrular; boş konumu `null` yazar. Puan, maç sayısı ve `is_discoverable` bu güncellemeye girmez. Keşfede görünme `setDiscoverable` ile ayrı yazılır.

**`match_message_repository.dart`**  
Mesaj sayfası, gönderim ve Realtime insert akışı. Realtime kaydında görünen ad yoksa profil tablosundan bir kez çekilir.

**`chat_notification_repository.dart`**  
Son bildirimler, okunmamış sayı, maç bazında veya toplu okundu, kendi kullanıcısına ait insert akışı. İstemci bu tabloya satır eklemez.

### Modeller

Modeller Flutter widget’ı bilmez. `fromJson` Supabase satırını Dart nesnesine çevirir.

| Dosya | Ne taşır |
| --- | --- |
| `player_profile.dart` | Ad, konum, mevki, maç sayısı, puan, telefon, görünürlük, `isDiscoverable`. `isReadyForApp` ve `visibleFacts`. |
| `player_position.dart` | Sabit liste: Kale, Defans, Orta saha, Forvet. `isPlayerPosition`. |
| `match_listing.dart` | İlan, biçim, kitle, kontenjan, katılımcı kimlikleri. `matchFormats` ve `matchAudiences`. `CreateMatchInput.validate` başlık, konum, biçim, kitle, gelecek zaman ve enlem/boylam çiftini kontrol eder. Kontenjan biçimden gelir. |
| `field_venue.dart` | Saha adı, konum, puan, saatlik ücret, açık mı, koordinat. |
| `field_review.dart` | Saha yorumu: puan, metin, yazar adı, zaman. |
| `lineup_slot.dart` | Oyuncunun saha üzerindeki `side`, `x`, `y` kaydı. Kayıtsız oyuncu yerel olarak `-1, -1`. |
| `pitch_template.dart` | Biçime göre ev sahibi ve rakip pozisyonları. `placeOnRole`, `clearPlacement`, `lineupLines`. Yapışma eşiği `0,07`. |
| `match_message.dart` | Mesaj gövdesi ve gönderen adı. `requireMessageBody` boş ve 1000 karakter üstünü reddeder. |
| `chat_notification.dart` | Zil satırı. `read_at` doluysa okunmuş sayılır. |
| `rateable_match.dart` | Birlikte oynanmış geçmiş maç ve varsa eski puan. |

Eski serbest metin mevki (“Kaleci” gibi) listede yoktur. `isReadyForApp` bunu hazır saymaz; kullanıcı kuruluma geri döner ve listeden seçer.

### Widget’lar

**`paged_list_view.dart`**  
Aşağı çekerek yenileme ve listenin sonuna yaklaşınca `onLoadMore`. Her satırı `RiseIn` ile sarar. Varsayılan hareket `rise`’tır. Sahalar `sweep`, oyuncular `pop` geçirir.

**`rise_in.dart`**  
`MotionKind`: `rise` alttan, `sweep` yandan, `pop` ölçekle, `drift` soldan. `rise` 30 piksel aşağıdan kayar ve %96,5'ten tam boya büyür. Satırlar 65 ms arayla gelir, gecikme en fazla 7 adımdır; ekran dışındaki satırlar sırada beklemez. `BounceIn` ana sayfadaki etkinlik düğmesini belirtir. `Timer` kullanmaz.

**`motion_pages.dart`**, **`motion_nav_bar.dart`**  
Sekme geçişi 460 ms. Giden sayfa gelen sayfanın altında durur, böylece durum kaybolmaz. Alt çubukta seçili sekmenin arkasında bir hap kayar; çubuğun üst çizgisinde küçük bir top seçili sekmeye yuvarlanır ve kat ettiği yol kadar döner.

**`match_scene.dart`**  
Açılış ve giriş ekranının ortak maç sahnesi (`assets/animations/acilis.json`, Lottie). Sahne ekranı tamamen kaplayacak kadar büyütülür. Dar ekranda sahnenin bir kısmı görünür; `_CameraScene` içindeki `_track` tablosu her karede aksiyonun yatay merkezini tutar ve kadraj ona göre kayar. Dosya açılamazsa `AnimatedPitchMark` gösterilir.

**`animated_pitch_mark.dart`**  
Çizilmiş saha işareti. Sahne dosyası açılamadığında yedek olarak kullanılır. Başlama gecikmesi bir `Timer` ile tutulur ve `dispose` içinde iptal edilir.

**`lineup_board.dart`**  
Şablon belirteçleri, sürükle-bırak ve yazılı diziliş. Yalnız organizatör sürükler. Herkes listeyi okur.

**`app_card.dart`**, **`empty_state.dart`**, **`async_body.dart`**  
Kart basılınca parmağın bastığı köşe içeri göçer (en fazla 0,075 radyan 3B eğilme), bırakınca `elasticOut` ile yaylanarak yerine oturur. `heroTag` verilirse kartın zemini aynı etiketli bir zemine uçar. Boş liste hafifçe yüzer. `AsyncBody` yükleniyor, hata, boş ve hazır hallerini `AnimatedSwitcher` ile değiştirir; yüklenirken `SkeletonList` çim şeritli iskelet kartlar gösterir, üzerlerinden çapraz bir ışık bandı geçer (`GrassShimmerPainter`).

**`rolling_text.dart`**  
Skorbord gibi dönen yazı. Değişen her karakter kendi hücresinde aşağıdan yukarı kayar. Kontenjan (`RosterMeter`) ve kişi başı ücret bunu kullanır.

**`goal_celebration.dart`**  
`showGoalCelebration(context)` üst katmana konfeti ve büyüyüp sönen “GOL!” yazısı ekler, 2,4 saniyede kendiliğinden kalkar ve dokunuşları engellemez. Maç oluşturulunca çağrılır.

**`player_position_field.dart`**  
Mevki açılır listesi. `emptyLabel` verilirse “Tümü” veya “Fark etmez” gibi boş bir seçenek eklenir ve `onChanged` boş string’i `null` yapar. Kurulumda `emptyLabel` yoktur; alan zorunludur.

**`match_card.dart`**  
Ana sayfa kartı. İki `Hero` vardır: başlık (`match-title-<id>`) ve kartın zemini (`match-card-<id>`). Zemin, maç detayındaki üst panelin zeminine uçar; kart büyüyüp sayfaya dönüşmüş gibi görünür. İkisi iç içe değil, yan yanadır. Kart `Dismissible` ile sarılıdır: sağa kaydırınca katıl (katıldıysa ayrıl), organizatör için sola kaydırınca sil. Eylem çalışır, kart yerine döner; ayrılma ve silme yine onay sorar.

### Bildirimler

**`chat_presence.dart`**  
O an açık olan sohbetin maç kimliği. Statik bir alandır. Amaç, o sohbetin içindeyken zilin artmamasıdır.

**`local_chat_notifications.dart`**  
`flutter_local_notifications`. Kanal adı “Maç sohbeti”. Yalnız Android ve iOS. Uygulama süreci ayaktayken (ana ekrana alınmış, süreç öldürülmemiş) bildirim basar. Dokununca payload’daki maç kimliğiyle sohbet açılır.

**`chat_push.dart`**  
Uygulama süreçten silindiğinde de uyarı gitsin diye Firebase Messaging hazırlığı. `google-services.json` yoksa `initializeApp` düşer, hata günlüğe yazılır, uygulama normal açılır. Jeton `register_device_token` RPC'siyle `device_tokens` tablosuna yazılır; aynı cihazda hesap değişirse jeton yeni kullanıcıya geçer. Çıkışta `ChatPush.forgetDevice()` satırı ve FCM jetonunu siler. Uç fonksiyon `supabase/functions/send-chat-push/index.ts` bu jetonlara FCM gönderir. Uç yalnızca `x-webhook-secret` header'ı `CHAT_PUSH_WEBHOOK_SECRET` ile eşleşirse çalışır, gövdeden yalnızca bildirim kimliğini alır ve içeriği veritabanından okur. FCM'nin `UNREGISTERED` dediği jetonlar silinir. FCM etkinken arka planda ayrıca yerel bildirim gösterilmez. Bu dosya ve bir veritabanı webhook’u kurulmadan kapalı uygulama çalmaz. Açılınca kaçırılan mesajlar zil panelindedir; çünkü satırlar tetikleyiciyle `chat_notifications` içine yazılmıştır.

### Yardımcılar

**`phone_number.dart`**  
`05123456789` ve `5123456789` değerlerini `+905123456789` yapar. Saklanan biçim veritabanı kısıtıyla aynıdır: `+[1-9][0-9]{9,14}`.

**`field_search.dart`**  
Arama metnindeki `%`, `_` ve `\` işaretlerini LIKE jokerinden çıkarır. Böylece kullanıcı yüzde yazınca “her şey” aranmaz.

**`location_address.dart`**  
Koordinattan okunur adres. Maç konumu hem metin hem enlem/boylam tutabildiği için vardır.

**`device_location.dart`**  
Cihaz konum izni ve okuma. Hata metni zaten kısa Türkçedir.

**`date_format.dart`**  
Maç tarihi ve sohbet saati (`HH:mm`).

### Testler

`test/` ekranı Supabase’e bağlamadan doğrular. Örnekler: sayfanın 21. satırı “devamı var” yapması, telefon normalizasyonu, profilin konumsuz hazır sayılması, kurulumda seçilen mevkinin kayda gitmesi, sohbet bildiriminin okunmamış görünmesi, splash yazısının ilk karede durması. Repository’ler kurucuda istemci aldıkları için testler sahte alt sınıf geçirebilir.

### Android ve iOS kabuğu

- Paket kimliği her iki platformda `com.halisahakampusu.app`.
- Android giriş dönüşünü `MainActivity` dinlemez. `CallbackActivity` (`flutter_web_auth_2`) dinler. Aksi halde tarayıcı sekmesi açık kalır ve PKCE kodu iki kez tüketilebilir.
- `POST_NOTIFICATIONS` izni manifesttedir.
- `flutter_local_notifications` için core library desugaring açıktır.
- Google Services eklentisi yalnız `android/app/google-services.json` duruyorsa uygulanır. Dosya yokken derleme bu eklentiye takılmaz.
- Yayın imzası hâlâ debug anahtarıdır. Mağaza yüklemesi ayrı imza ister.
- iOS URL şeması `io.supabase.halisaha` ve konum izin metni tanımlıdır. IPA üretmek Mac ve Xcode ister.

## 3. Kritik akışlar

### Sayfalama

Amaç, tablonun tamamını telefona indirmemektir. Sayfa boyu her yerde `ListPage.pageSize`, yani 20.

PostgREST `range` uçları **dahil** eder. `range(0, 20)` 21 satır döner. Bu kasıtlıdır:

```dart
int inclusiveRangeEnd(int offset) => offset + 20;
```

`ListPage.fromFetched` 21. satırı görürse ilk 20’yi saklar ve `hasMore = true` der. 21. satır ekrana çizilmez; yalnız “bir sayfa daha var” bilgisidir. Satır 20 veya daha azsa devam yoktur.

İkinci sıralama sütunu `id`’dir. Aynı zamana veya aynı ada sahip iki kayıt sayfa sınırında yer değiştirmez.

`PagedSnapshot.generation`, “ara” tuşuna iki kez basıldığında eski cevabın yeni listeyi ezmesini engeller. Ekran, cevabı işlemeden önce neslin hâlâ kendisininki olup olmadığına bakar.

Sohbet sayfası aynı 21-satır hilesini kullanır, sonra sırayı çevirir. Ofset `_serverCount`’tur. Kullanıcı sohbeti açıkken üç yeni mesaj gelirse, “daha eski” isteği bu üç mesajı ofset sanmaz.

Keşfet ve sahalar da aynı `range` mantığındadır. Keşfet limiti ayrıca SQL’de 50 ile tavanlanır. İstemci `pageSize + 1` yani 21 gönderir.

### Keşfet süzgeci ve boş profiller

Süzgeç istemcide `where` ile yapılmaz. Yapılsaydı 2. sayfa, 1. sayfada elenen kayıtlar yüzünden kayardı. `ProfileRepository.listPlayers` `list_players` fonksiyonunu çağırır. Boş mevki veya boş konum parametreye `null` gider ve SQL o koşulu uygulamaz.

Sıra dört parçadır:

1. Eksik profil bayrağı. Mevki **veya** konum boşsa (ya da yalnız boşluktan ibaretse) `1`, ikisi de doluysa `0`. Küçük olan öndedir. Bu bayrak sayfalar boyunca geçerlidir; “önce alfabetik, sonra bu sayfanın içinde eksikleri alta at” yapılmaz. İkincisi 2. sayfada dolu bir profili eksiklerin arasına sokardı.
2. Mevki, boşlar sonda (`nullif` + `NULLS LAST`). `""` ile `NULL` aynı kabul edilir.
3. Konum, aynı kural.
4. Görünen ad, sonra `id`.

`ilike` kullanılmadan önce `%`, `_` ve `\` kaçırılır. Filtre “orta” yazınca “Orta saha” gelir; “%” yazınca bütün tablo gelmez.

### Hata metinleri

İki katman vardır.

`guardRepositoryCall` repository’nin catch’idir. Bilinen kodlar:

| Kod | Kullanıcıya |
| --- | --- |
| `23505` | Bu kayda zaten eklendiniz. |
| `PGRST301` | Oturum doğrulanamadı. Lütfen tekrar giriş yapın. |
| `42501` | Bu işlem için yetkiniz yok. |
| `AuthException`, zaman aşımı | Oturum veya bağlantı cümlesi |
| diğer | Metodun kendi cümlesi (“Maçlar yüklenemedi.” gibi) |

Teknik metin `debugPrint('halisaha.repository: ...')` ile günlüğe gider.

`userVisibleError` ekranın son süzgecidir. `AppRepositoryException` ise kendi cümlesini gösterir. Metin “Exception”, “Postgrest” veya “AuthApi” içeriyorsa, ya da 180 karakterden uzunsa, kullanıcıya “Bir sorun oluştu…” denir. Kısa ve teknik olmayan bir cümle (cihaz konumu hatası gibi) olduğu gibi geçer.

Ekranlar `error.toString()` basmaz. Repository fırlatır, ekran `userVisibleError` çağırır.

### Google’dan ana sayfaya

1. Auth sekmesi kapanır, `getSessionFromUrl` oturumu yazar.
2. `on_auth_user_created` tetikleyicisi `profiles` satırı açar. Ad, Google metadata’sından, yoksa e-postanın `@` öncesinden, o da yoksa “Oyuncu” olur.
3. `ProfileSetupGate` profili ve telefonu okur.
4. Mevki listede yoksa veya telefon boşsa kurulum ekranı kalır.
5. Kayıt `profiles` üzerinde ad, konum, mevki günceller ve `profile_contacts` satırını upsert eder.
6. Kapı profili yeniden okur. `isReadyForApp` doğruysa sekmeler açılır.

### Maç oluşturma ve katılma

İstemci `matches` tablosuna `insert` atamaz; bu yetki alınmıştır. `create_match` tek transaction’da ilanı ve organizatörün katılım satırını yazar. İkinci insert düşerse ilan da kalmaz. 10 argümanlı sürüm `p_format` ve `p_audience` alır, istemcinin gönderdiği kontenjanı yok sayar ve kontenjanı biçimden üretir. Eski 8 argümanlı sürüm silinmez.

Ana sayfa listesi, `matches` üzerindeki `SELECT` politikasına bağlıdır. Politika `match_invites` okur, davet politikası da `matches` okursa Postgres sonsuz özyinelemeye girer ve liste boş kalır. `is_invited_to_match` security definer’dır ve bu döngüyü keser. Görünen ilanlar: `audience = public`, ya da çağıran organizatör, katılımcı veya davetlidir.

Katılım `match_participants` insert’idir. `guard_match_participant_insert` şunları satır kilitliyken kontrol eder: çağıran kendi kimliğiyle mi katılıyor, maç açık ve gelecekte mi, telefonu var mı, kontenjan dolu mu. Eşzamanlı iki katılım kontenjanı bir kişide aşmasın diye maç satırı `FOR UPDATE` kilitlenir. Herkes yalnızca kendini ekler; organizatörün başkasını eklediği yol kapatıldı. Kişisel çevre ilanında telefon daveti (`match_invites`) ya da kadro daveti (`match_player_invites`) gerekir. Çıkarma `remove_match_player` ile olur. Kadrodan çıkan oyuncunun diziliş satırı tetikleyiciyle silinir.

Ayrılma kendi satırını siler. Organizatörün kendisi için ayrılma düğmesi kapalıdır. Organizatör ilanını silebilir.

### Sohbet bildirimi

1. Üye mesaj insert eder. RLS, gönderenin kendisi ve maç üyesi olmasını ister.
2. `notify_match_message` (security definer) diğer katılımcılar için `chat_notifications` satırı yazar. Gönderene yazılmaz.
3. Realtime bu satırı alıcının uygulamasına iter.
4. Uygulama öndeyse SnackBar, arka plandaysa yerel bildirim, aynı sohbet açıksa sessiz okundu.
5. Kullanıcı zili açınca son 40 satırı görür.

Tetikleyici `net.http_post` çağırmaz. Push ucu ayrıdır. Uç hata verirse mesaj insert’i geri alınmasın diye bildirim satırı ve push birbirine bağlanmamıştır.

## 4. Güvenlik ve veritabanı

İstemciye güvenilmez. Her kuralın bir sunucu karşılığı vardır. İstemci tarafı yalnızca erken ve anlaşılır mesaj içindir.

### RLS neyi çözer

RLS açıkken politika yoksa erişim yoktur. Politikalar **satır** seçer: “bu kullanıcının satırı mı?”. Sütun seçmez. Sütun için ayrıca `GRANT` vardır.

| Tablo | Kim okur | Kim yazar |
| --- | --- | --- |
| `profiles` | Oturum açmış herkes. Liste fonksiyonu yalnız `is_discoverable` olanı verir. | Kişi kendi satırında ad, konum, mevki, `is_discoverable`. Insert’te bir de `id` ve `avatar_url`. |
| `profile_contacts` | Yalnız numaranın sahibi | Yalnız sahibi. `visibility`: `hidden`, `organizer`, `match`. |
| `fields` | Oturum açmış herkes | İstemci yazamaz. Ortalama puanı `submit_field_review` yazar. |
| `field_reviews` | Oturum açmış herkes | Doğrudan yazılmaz. `submit_field_review`. Kişi başına bir satır. |
| `matches` | Genel ilan, organizatör, katılımcı veya davetli | Insert yok. Update ve delete yalnız organizatör. Oluşturma `create_match`. |
| `match_participants` | Oturum açmış herkes | Kişi kendini ekler (davet kabulü de `accept_match_invite` ile kendini ekler). Silme: kendisi (organizatör kendi maçından ayrılamaz) veya organizatör `remove_match_player` ile. |
| `match_player_invites` | Davetli ve daveti gönderen | Yalnızca `invite_match_player`, `accept_match_invite`, `decline_match_invite`. |
| `match_invites` | İlgili organizatör, davetli veya üye | Organizatör `invite_player_by_phone` ile yazar. |
| `match_lineup` | Maç üyesi | Organizatör upsert ve delete. `x` ve `y` 0 ile 1 arasındadır. `side` `home` veya `away`. |
| `player_ratings` | Doğrudan kimse | Doğrudan kimse. `submit_player_rating`. |
| `match_messages` | Maç üyesi | Üye, `sender_id = auth.uid()`. Update ve delete yok. |
| `chat_notifications` | Satırın sahibi | Sahibi yalnız `read_at`. Insert tetikleyiciye ait. |
| `device_tokens` | Jetonun sahibi | `register_device_token` jetonu oturumdaki kullanıcıya bağlar. Sahibi kendi jetonunu siler. |

`security definer` fonksiyonlar tablo sahibinin haklarıyla çalışır. Bu yüzden `submit_player_rating` puan sütununu güncelleyebilir, `notify_match_message` başkasının bildirim satırını ekleyebilir, `get_match_contacts` başkasının telefonunu üyelik kontrolünden sonra döndürebilir. Bu fonksiyonların `search_path` değeri boştur; içeride şema adları `public.` ve `auth.` ile yazılır.

`security invoker` fonksiyon çağıranın hakkıyla çalışır. `list_players` ve `is_match_member` böyledir. Politika zaten oturum açmış kullanıcıya profil okuma verdiği için liste çalışır.

### Kilitli güven sütunları

`rating`, `matches_played` ve `avatar_url` istemcinin `UPDATE` listesinde yoktur. Buna ek bir tetikleyici vardır: `protect_profile_trust_columns`. Çağıran rol `authenticated` ise ve bu üç sütundan biri değiştiyse işlemi reddeder. Tetikleyici `security invoker` olduğu için `current_user` gerçekten istemci rolüdür. `submit_player_rating` definer olduğu için bu kilidin dışında kalır ve ortalamayı yazabilir. Burada `auth.role()` kullanılmaz; definer fonksiyonda o değer “authenticated” görünebilir ve kendi yazmasını da kilitlerdi.

### Telefon

Telefon `profiles` içinde durmaz. Keşfet sorgusu `select *` yapsa bile numara o tabloda yoktur. Numara `profile_contacts` içindedir ve RLS yalnız sahibine okutur. Maç arkadaşının numarası `get_match_contacts` ile gelir. Fonksiyon, çağıranın o maçın üyesi değilse exception atar. `visibility = hidden` ise numara dönmez. `organizer` ise yalnız organizatör görür. `match` ise maçtaki herkes görür. Varsayılan `match`’tir. Biçim hem Dart `normalizePhoneNumber` hem `profile_contacts_phone_number_format` kısıtındadır: `+[1-9][0-9]{9,14}`.

`profiles.is_discoverable` varsayılan `false`’tur. Oyuncu anahtarı açmadan listede çıkmaz. `list_players` ayrıca `id <> auth.uid()` şartı koyar.

### Maç bütünlüğü

- Doğrudan `matches` insert’i yoktur.
- `create_match` telefon ister, organizatörü katılımcı yapar, ikisini tek transaction’da yazar.
- Katılım tetikleyicisi kimlik, açık maç, gelecek zaman, telefon ve kontenjanı kilit altında kontrol eder.
- Aynı kişi aynı maça ikinci kez eklenemez; birincil anahtar `(match_id, user_id)`. İstemci bunu `23505` ile “Bu kayda zaten eklendiniz.” diye gösterir.
- `player_ratings` birincil anahtarı `(match_id, rater_id, rated_user_id)`. Tekrar puan yeni satır açmaz, `ON CONFLICT` ile günceller. Kişi kendini puanlayamaz. İkisi de o maça katılmış olmalıdır ve maç başlamış olmalıdır.

### Sohbet bütünlüğü

Mesaj gövdesi veritabanında da 1–1000 karakterdir (`btrim`). Üyelik `is_match_member`: organizatör **veya** katılımcı. `create_match` organizatörü katılımcı yaptığı için iki koşul çoğu kayıtta örtüşür. Eski bir satırda katılımcı insert’i yoksa organizatör yine de sohbete girebilsin diye ikisi birden durur.

Bildirim satırının `replica identity full` olması, Realtime’ın güncellemede eski kaydı da taşıyabilmesi içindir. İstemcinin `GRANT`’ı bu tabloda yalnız `select` ve `read_at` güncellemesidir.

### İstemcinin yaptığı, sunucunun yine de yaptığı

| İstemci | Sunucu |
| --- | --- |
| Telefonu maçtan önce arar | `create_match` ve katılım tetikleyicisi tekrar arar |
| Puanı 1–5 sanır | `submit_player_rating` aralığı ve ortak maçı tekrar arar |
| Mesaj uzunluğunu keser | Tablo `check` kısıtı tekrar keser |
| Ayrıl düğmesini organizatörde gizler | Silme politikası organizatörün kendini silmesini tek başına engellemez |
| Keşfette boş profili alta atmaz | `ORDER BY` bayrağı atar |

Son satırdaki organizatör ayrılması bir ekran kuralıdır. Sunucu, organizatör katılımcı satırını silen bir isteği, silme politikası “kendisi veya organizatör” dediği için kabul eder. Arayüz bu düğmeyi kapalı tutar.

### Şema dosyaları

Boş bir Supabase projesine `supabase/schema.sql` bir kez uygulanır. İçinde örnek saha satırları da vardır.

Yaşayan bir projede `schema.sql` baştan çalıştırılmaz. `supabase/migrations/` tarih sırasıyla uygulanır:

| Dosya | Ne kilitler |
| --- | --- |
| `20261001_harden_match_creation.sql` | Maçı fonksiyona alır |
| `20261001_align_client_schema.sql` | İstemciyle şema hizası |
| `20261002_add_fee_per_person.sql` | Kişi başı ücret |
| `20261003_match_contacts_and_capacity.sql` | Telefon RPC’si ve kontenjan |
| `20261003_restrict_profile_match_and_phone.sql` | Güven sütunları, insert yasağı, E.164 |
| `20261005_list_players.sql` | Keşfet sırası ve süzgeç |
| `20261006_match_messages.sql` | Sohbet |
| `20261006_chat_notifications.sql` | Bildirim, tetikleyici, `device_tokens` |
| `20261007_events_fields_invites_lineup.sql` | Biçim, kitle, saha ücreti ve koordinat, davet, diziliş, 10 argümanlı `create_match`. Eski 8 argümanlı fonksiyon durur. |
| `20261007_fix_match_list_policy.sql` | Ana sayfa listesindeki RLS özyinelemesini keser |
| `20261007_field_reviews.sql` | Saha puanı ve yorumu |
| `20261010_discoverable_roster.sql` | `is_discoverable`, süzülmüş `list_players`, `add_match_player` (5 Kasım'da kaldırıldı), `remove_match_player` |
| `20261012_*.sql` | RLS ve fonksiyon güvenlik süpürmesi |
| `20261105_consent_invites_and_hardening.sql` | Rıza tabanlı kadro daveti, telefon davetinde kimlik gizliliği, maç güncelleme sınırları, sunucu tarih kontrolü, `register_device_token`, diziliş temizliği, profil tetikleyicisi düzeltmesi. Eski 8 argümanlı `create_match` kaldırılır. |

Yaşayan veritabanında `schema.sql` ve bütün etkinlik dosyası yeniden çalıştırılmaz. Ana sayfa boşsa, saha yorumu yazılamıyorsa veya “Beni bulabilsinler” hata veriyorsa ilgili kısa dosya SQL Editor’da bir kez çalıştırılır. `20261007_events_fields_invites_lineup.sql` daha önce başarıyla bittiyse tekrar yapıştırılmaz.

## Okuma sırası

Kodu ilk kez açan biri için kısa yol:

1. `lib/main.dart` ve `lib/app.dart` — süreç ve kapılar.
2. `lib/auth/auth_gate.dart`, `profile_setup_gate.dart` — kim içeri girer.
3. `lib/screens/main_navigation.dart` — beş sekme, hareket ve zil. Sahalar `field_search_screen.dart`, oyuncular `player_explore_screen.dart`.
4. `lib/data/list_page.dart`, `repository_exception.dart` — her listenin ve her hatanın ortak dili.
5. `lib/data/match_repository.dart` ve `profile_repository.dart` — yazma işlemlerinin çoğu.
6. `supabase/schema.sql` içinde `create_match`, `guard_match_participant_insert`, `protect_profile_trust_columns`, `list_players`, `is_match_member`, `notify_match_message`. `schema.sql` 5 Kasım migration'ı dahil son durumu içerir.

Bu altı durak, ekranların geri kalanını tahmin edilebilir kılar. Yeni bir ekran eklenecekse ağ çağrısı yine bir repository metoduna, kullanıcıya görünen hata yine `userVisibleError` içine, kalıcı kural yine SQL politikasına veya fonksiyona yazılır.

## 5. Ekim 2026’de eklenen davranış

Bu bölüm, rehberin geri kalanına sonradan giren ve ekranda görünen kuralların kısa haritasıdır.

| Konu | İstemci | Sunucu |
| --- | --- | --- |
| Etkinlik | 5/5–11/11 ve Genel / Kişisel çevre | `matches.format`, `matches.audience`, kontenjan biçimden |
| Yakın saha | Nominatim’de “halı saha” adı | `nearest_fields` durur ama düğme onu çağırmaz. Koordinatı boş sahalar o RPC’de elenir. |
| Telefon | Gizli / yalnız organizatör / maçtakiler | `profile_contacts.visibility`, `get_match_contacts` |
| Rehber | Tek kişi seçilir, defter yüklenmez | `invite_player_by_phone` |
| Oyuncular | Takımlar sekmesi. Anahtar kapalıysa listede yok. | `profiles.is_discoverable`, `list_players` |
| Kadro yetkisi | Organizatör davet eder, oyuncu kabul eder; organizatör çıkarır | `invite_match_player`, `accept_match_invite`, `remove_match_player` |
| Diziliş | Şablon belirteç ve yazılı liste | `match_lineup`. Yerleşmemiş oyuncu satır olarak durmaz. |
| Saha yorumu | 1–5 ve 3–400 karakter | `field_reviews`, `submit_field_review` ortalama yazar |
| Tema | Sistem. Açık: kırık beyaz ve saha yeşili. Koyu: kömür ve neon yeşil. | Yok |
| Açılış | Yüzdeli çubuk, dönen işaret | Yok. Çubuk Supabase ve ilk kareye bağlıdır. |
| Hareket | Sekme, kart, boş liste ve düğme ayrı hareket | Yok |

Diziliş şablonları, biçimin bir yarısı için ev sahibi rollerini sabitler ve rakibi `y = 1 - y` ile üretir. 5/5 kaleci ve dörder saha oyuncusu, 6/6 ve 7/7 orta sahayı, 8/8 üçlü savunmayı, 11/11 4-4-2 düzenini kullanır. İki forvet çizgisi yapışma eşiğinin dışında durur; aksi halde karşı takımın oyuncusu yanlış belirtece kilitlenir.

## Görsel dil: "Derbi"

Tema `lib/theme/app_theme.dart` içindedir. Yeni ekran yazarken renkleri elle seçmek yerine `context.palette` rolleri kullanılır. Rol adları eskiden kalmadır; anlamları tablodadır.

| Rol | Koyu | Açık | Nerede |
| --- | --- | --- | --- |
| `scaffold` | `#0B1228` stadyum laciverti | `#EEF2FA` | Sayfa zemini |
| `surface` / `raised` | `#131C38` / `#1B2649` | beyaz / `#F5F7FC` | Kart, yükseltilmiş yüzey |
| `line` | `#27345E` | `#D9DFEE` | Kart kenarı, ayraç. Gölge kullanılmaz. |
| `mint` | `#2EE59D` elektrik yeşili | `#07784F` koyu çim | Ana düğme, seçili sekme, saat |
| `turf` / `clay` | elektrik yeşili | koyu çim | Olumlu durum, ücret |
| `gold` | `#FF7A59` mercan | `#C63D22` koyu mercan | Yıldız, "aranıyor" etiketi, dolu kadro, “GOL!” |
| `mintDeep` + `onDeep` | kraliyet mavisi + beyaz | koyu lacivert + beyaz | Avatar, kendi mesaj balonun |

- Yazı: başlık ve rakamlarda **Barlow Condensed** (`AppTheme.displayFont`), metinde **Barlow** (`AppTheme.bodyFont`). Dosyalar `assets/fonts`, lisans OFL.
- Köşe: kart `AppTheme.radius` (16), büyük panel `panelRadius` (22), kontrol `controlRadius` (12).
- Skorbord parçaları `lib/widgets/scoreboard.dart`: `KickoffClock` (büyük saat), `RosterMeter` (her oyuncu yeri bir çentik, sayı `RollingText` ile döner), `PitchLinesPainter` (silik saha çizgileri).
- Hareket `AppMotion`: 160 / 240 / 320 ms, `easeOutCubic` giriş. Kartta basınca eğilme ve bırakınca yaylanma, listede sırayla kayarak belirme, kartın detaya büyümesi, kaydırma eylemleri, maç oluşturulunca gol kutlaması. Sekmeler arasında "fade through" geçişi (`MotionPages`). Telefonda "animasyonları azalt" açıksa (`context.reduceMotion`) hepsi anında yerine oturur.
- Açılış sahnesi LottieFiles üzerindeki ücretsiz bir animasyondan uyarlandı (Lottie Simple License). Gökyüzü, bulutlar ve zemin palete göre gece renklerine boyandı; sahnedeki After Effects ifadeleri (Flutter'da çalışmaz) sabit değerlere çevrildi; boş biten son kareler kesildi.
