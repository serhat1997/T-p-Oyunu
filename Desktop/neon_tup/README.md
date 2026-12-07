# Neon Tüp – Sıvı Sırala

Her gün geri dönmek isteyeceğin, reklam + uygulama içi satın alma ile gelir getirmeye hazır bir Android (Flutter) bulmaca oyunu.

- Tür: sıvı/renk sıralama bulmacası (Water Sort ailesi), neon görünüm, sonsuz seviye
- Platform: Android (Flutter 3.x, Dart 3)
- Diller: Türkçe ve İngilizce (cihaz diline göre otomatik)
- Reklam: Google AdMob (banner + geçiş + ödüllü), UMP izin formu dahil
- Satın alma: "Reklamları Kaldır" (Google Play Faturalandırma)

> Proje Flutter 3.32 ile derlendi; `flutter analyze` temiz, `flutter test` geçiyor. Paket adı: `com.serhat.neontup`. Hedef SDK: API 36 (Android 16).

---

## 1) Gereksinimler (bilgisayarınızda)

| Araç | Not |
|---|---|
| Flutter SDK (güncel stable) | `flutter doctor` çalışmalı |
| Android SDK + lisanslar | Android Studio ile gelir. Lisanslar için: `flutter doctor --android-licenses` |
| Python 3 | Sadece derleme betiği ve ses/ikon üretimi için |
| JDK | Android Studio'nun JDK'sı yeterli (Flutter otomatik bulur) |

## 2) APK'yı üret (tek komut)

Proje klasörünün içinde:

**Windows:** `build_apk.bat` dosyasına çift tıklayın (ya da terminalde `build_apk.bat`)

**macOS / Linux:** `./build_apk.sh`

İlk derleme 5–15 dakika sürebilir (Gradle indirmeleri). Bitince APK şurada olur:

```
dist/NeonTup-v1.0.0-release.apk
```

Seçenekler:

```
python tools/build_apk.py --debug        # daha hızlı derleme (test için)
python tools/build_apk.py --split        # ABI'ye göre küçük APK'lar (arm64 için olanı kullanın)
python tools/build_apk.py --aab          # Play Store için .aab paketi de üretir (android/key.properties şart)
python tools/build_apk.py --prepare-only # sadece android/ klasörünü hazırla, derleme yapma
python tools/build_apk.py --sync-package # android/ başka paket adıyla oluşmuşsa config.dart'takine çevir
```

Betik otomatik olarak: Android klasörünü oluşturur, paket adını (`namespace`, `applicationId`, `MainActivity`) `lib/config.dart` içindeki `packageId` ile eşler ve doğrular, internet iznini ve AdMob kimliğini ekler, uygulama adını/ikonunu ayarlar, minSdk'yi 24'e, compileSdk/targetSdk'yi 36'ya yükseltir, release imzalamasını `android/key.properties` dosyasına bağlar, `flutter pub get` ve `flutter build apk` çalıştırır. Tekrar çalıştırmak güvenlidir; hiçbir şeyi iki kez eklemez.

**Paket adı:** `com.serhat.neontup`. Tek kaynak `lib/config.dart` → `packageId`. `android/` klasörü git'e eklenmez, her bilgisayarda betik tarafından bu değerle üretilir. Android tarafındaki paket adı `packageId` ile uyuşmazsa betik durur ve ne yapılacağını söyler. Paket adı Play'de yayınlandıktan sonra **değiştirilemez**.

## 3) Telefona gönder

- **Kolay yol:** `dist/` içindeki `.apk` dosyasını Google Drive / WhatsApp / USB ile telefona atın, dosyaya dokunup kurun ("bilinmeyen kaynaklardan yüklemeye izin ver" istenirse onaylayın).
- **USB ile:** telefonda USB hata ayıklamayı açın, ardından `adb install -r dist/NeonTup-v1.0.0-release.apk`.
- **Doğrudan çalıştırma:** telefon USB'deyken `flutter run --release`.

## 4) Test reklamları → gerçek reklamlar

Varsayılan olarak oyun **Google'ın test reklamlarını** gösterir (güvenli, gelir getirmez; "Test Ad" etiketi görürsünüz). Yayına çıkarken:

1. https://admob.google.com adresinde hesap açın, uygulamayı ekleyin ve 3 reklam birimi oluşturun: **Banner**, **Interstitial (geçiş)**, **Rewarded (ödüllü)**.
2. `lib/config.dart` içinde:
   - `useTestAds = false` yapın
   - `prodAppId`, `prodBannerId`, `prodInterstitialId`, `prodRewardedId` alanlarına kendi kimliklerinizi yazın
   - `privacyPolicyUrl` alanına gerçek gizlilik politikası adresinizi yazın
3. Yeniden derleyin (`build_apk.bat`). Betik manifest'teki AdMob App ID'yi otomatik günceller.

> **Kendi reklamlarınıza asla tıklamayın** (hesabınız kapatılabilir). Test için hep test modunu kullanın.

## 5) Play Store'a yayın kontrol listesi

- [ ] Kendi **imzalama anahtarınız** (keystore) ve `android/key.properties` ile `--aab` derlemesi (aşağıdaki *İmzalama anahtarı* bölümü). Anahtarı kaybetmeyin.
- [ ] Benzersiz paket adı (`lib/config.dart` → `packageId`, şu an `com.serhat.neontup`) – yayınlandıktan sonra değiştirilemez.
- [ ] Her yüklemede sürüm numarasını artırın (aşağıdaki *Sürüm numarası* bölümü).
- [ ] Gizlilik politikası sayfası (AdMob + Play için şart) ve Play Console **Data safety** formu (reklam kimliği kullanıldığını belirtin).
- [ ] Play Console'da `remove_ads` kimlikli **tek seferlik ürün** (uygulama içi ürün) oluşturun, fiyatı belirleyin (ör. 79,99 TL).
- [ ] Yeni kişisel geliştirici hesabıysanız: yayından önce **en az 12 test kullanıcısıyla 14 gün kapalı test** zorunlu.
- [ ] Mağaza görselleri: `store/icon_512.png` ve `store/feature_graphic.png` hazır; telefon ekran görüntülerini kendi cihazınızdan alın.
- [ ] Hedef kitleyi **13+/genel** seçin (çocuklara yönelik "Aile" programı reklam kurallarını sıkılaştırır).

### İmzalama anahtarı (Play Store için)

Play Store'a yüklenen paket **sizin** yükleme anahtarınızla imzalanmalıdır. Anahtarı bir kez oluşturun (proje klasöründe; `keytool`, Android Studio'nun JDK'sı ile gelir: `"C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe"`):

```
keytool -genkey -v -keystore neontup-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Komut bir şifre ve ad/kurum bilgileri sorar. Sonra `android/key.properties.example` dosyasını `android/key.properties` olarak kopyalayıp doldurun:

```
storePassword=<anahtar deposu şifresi>
keyPassword=<anahtar şifresi; keytool ayrı sormadıysa aynısı>
keyAlias=upload
storeFile=../neontup-upload.jks
```

- `storeFile` yolu `android/` klasörüne göredir (`../` = proje kökü). Tam yol da yazılabilir; Windows'ta da **düz eğik çizgi** kullanın: `C:/anahtarlar/neontup-upload.jks`.
- `key.properties`, `*.jks` ve `*.keystore` `.gitignore`'dadır: **depoya eklemeyin**, `.jks` dosyasının ve şifrelerin yedeğini güvenli bir yerde saklayın. Anahtar kaybolursa uygulamayı güncelleyemezsiniz (Play App Signing açıksa yükleme anahtarı Play Console'dan sıfırlatılabilir).
- `key.properties` varken `build_apk.bat` ve `--aab` derlemeleri bu anahtarla imzalanır.
- `key.properties` yoksa: `--aab` derlemesi hata verip durur. Normal APK derlemesi test için yine çalışır ama **debug anahtarıyla** imzalanır ve betik bunu açıkça uyarır. Bu APK Play Store'a yüklenemez.

### Sürüm numarası

Sürüm iki yerde tutulur ve aynı olmalıdır (betik uyuşmazlıkta durur):

- `pubspec.yaml` → `version: 1.0.0+1` (`1.0.0` kullanıcıya görünen sürüm, `+1` build numarası / versionCode)
- `lib/config.dart` → `version = '1.0.0'`

**Play'e her yüklemede `+` sonrasındaki build numarasını artırın** (`1.0.0+1` → `1.0.0+2`). Play aynı build numarasıyla ikinci yüklemeyi reddeder. Görünen sürümü değiştirirseniz (`1.0.1+3` gibi) `config.dart` içindeki `version` değerini de güncelleyin.

## 6) Neleri değiştirebilirsiniz? (`lib/config.dart`)

| Ayar | Anlamı |
|---|---|
| `interstitialStartLevel` | Geçiş reklamı kaçıncı seviyeden sonra başlasın (varsayılan 5) |
| `interstitialEveryNWins` | Kaç kazanılan seviyede bir (varsayılan 2) |
| `interstitialMinGapSec` | İki geçiş reklamı arası minimum süre (varsayılan 80 sn) |
| `freeCoinAdsPerDay`, `extraSpinsPerDay` | Günlük ödüllü reklam limitleri |
| `undoPackCost`, `hintPackCost`, `addTubeCost` | Coin fiyatları |
| `devGrantRewardsWithoutAd` | Sadece geliştirme: reklamsız ödül verir (yayında `false` kalmalı) |

Seviye zorluk eğrisi: `lib/logic/level_gen.dart` → `specForLevel`.
Günlük ödüller: `lib/core/app_state.dart` → `kDailyRewards`.
Temalar/renkler: `lib/core/theme.dart`. Metinler: `lib/core/l10n.dart`.

## 7) Oyunda neler var?

- Sonsuz seviye (çözülebilirlik çözücü ile doğrulanır), 12 renge kadar; "Zor" (tek boş tüp), "Gizemli" (altı `?` olan) ve her 10. seviyede "Boss" seviyeleri
- 1–3 yıldız, coin ödülü, seviye sonu "Coinleri 2'ye katla" (ödüllü reklam)
- Geri al, ipucu (çözücü ile gerçek çözüm hamlesi), ekstra tüp (reklam ya da coin)
- Takılma tespiti ve kurtarma seçenekleri
- Günlük meydan okuma (herkes için aynı bulmaca), 7 günlük giriş takvimi + seri, seri kurtarma (reklam)
- Şans çarkı (günde 1 ücretsiz + reklamla ekstra), günlük görevler + bonus, 13 başarım
- Mağaza: 5 tema, ipucu/geri alma paketleri, bedava coin (reklam), Reklamsız satın alma
- Ayarlar: ses/müzik/titreşim, dil, nasıl oynanır, gizlilik, satın almaları geri yükle, ilerlemeyi sıfırla
- Üretilmiş ses efektleri ve döngüsel arka plan müziği, kutlama konfetisi, cam tüp/sıvı animasyonları

## 8) Proje yapısı

```
lib/
  main.dart                 uygulama girişi
  config.dart               tüm ayarlar (reklam, ekonomi)
  core/                     durum/kayıt, ses, reklam, satın alma, tema, dil
  logic/                    bulmaca kuralları, çözücü, seviye üretici (UI'dan bağımsız)
  widgets/                  tüp çizimi, oyun tahtası, ortak bileşenler
  screens/                  açılış, ana menü, seviye haritası, oyun, ödüller, mağaza, ayarlar
assets/audio/               üretilmiş ses dosyaları
tools/                      build_apk.py, generate_assets.py (ses+ikon üretici)
test/logic_test.dart        birim testleri  ->  flutter test
docs/ANALIZ.md              pazar analizi, gelir stratejisi, yayın planı
store/                      Play Store ikon ve öne çıkan görsel
```

## 9) Sorun giderme

- `flutter` bulunamadı → Flutter'ı PATH'e ekleyin, yeni terminal açın.
- `Android licenses not accepted` → `flutter doctor --android-licenses` (hepsine `y`).
- Gradle/JDK hatası → `flutter doctor -v` çıktısına bakın; Android Studio'yu açıp SDK'yı güncelleyin.
- Reklam görünmüyor → internet açık mı? İlk açılışta izin formu çıkabilir. Test reklamları nadiren birkaç saniye gecikir.
- "Reklam şu an hazır değil" → ödüllü reklam yüklenirken biraz bekleyin.
- Satın alma "kullanılamıyor" → ürün Play Console'da tanımlı ve uygulama en az bir test kanalına yüklenmiş olmalı.
- Testleri çalıştırmak için: `flutter test`
