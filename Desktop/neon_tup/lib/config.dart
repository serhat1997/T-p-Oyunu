/// Oyunun tüm ayarlanabilir sabitleri tek yerde.
///
/// YAYINDAN ÖNCE:
///   1) [useTestAds] değerini `false` yap.
///   2) AdMob panelinden aldığın kendi ID'lerini aşağıdaki `prod...` alanlarına yaz.
///   3) [privacyPolicyUrl] alanına gerçek gizlilik politikası adresini yaz.
///   4) Play Console'da `remove_ads` adlı bir "tek seferlik ürün" oluştur (isteğe bağlı).
class Config {
  // ------------------------------------------------------------------
  // REKLAMLAR
  // ------------------------------------------------------------------

  /// true  -> Google'ın resmi TEST reklamları (güvenli, gelir getirmez).
  /// false -> Gerçek reklamlar (kendi AdMob ID'lerin gerekir).
  static const bool useTestAds = true;

  // --- Kendi AdMob ID'lerin (yayın için) ---
  static const String prodAppId = 'ca-app-pub-9625613102911691~1611231923';
  static const String prodBannerId = 'ca-app-pub-9625613102911691/5358905244';
  static const String prodInterstitialId = 'ca-app-pub-9625613102911691/6480415222';
  static const String prodRewardedId = 'ca-app-pub-9625613102911691/1355694012';

  // --- Google'ın herkese açık test ID'leri ---
  static const String testAppId = 'ca-app-pub-3940256099942544~3347511713';
  static const String testBannerId = 'ca-app-pub-3940256099942544/6300978111';
  static const String testInterstitialId = 'ca-app-pub-3940256099942544/1033173712';
  static const String testRewardedId = 'ca-app-pub-3940256099942544/5224354917';

  static String get bannerId => useTestAds ? testBannerId : prodBannerId;
  static String get interstitialId => useTestAds ? testInterstitialId : prodInterstitialId;
  static String get rewardedId => useTestAds ? testRewardedId : prodRewardedId;

  // --- Geçiş (interstitial) reklam sıklığı ---
  /// Bu seviyeden önce hiç geçiş reklamı gösterilmez (ilk izlenim korunur).
  static const int interstitialStartLevel = 5;

  /// Her kaç kazanılan seviyede bir geçiş reklamı denensin.
  static const int interstitialEveryNWins = 2;

  /// İki geçiş reklamı arasındaki minimum süre (saniye).
  static const int interstitialMinGapSec = 80;

  /// Mağazadaki "reklam izle, bedava coin kazan" günlük limiti.
  static const int freeCoinAdsPerDay = 10;

  /// Çarkta reklamla alınabilecek ekstra çevirme sayısı (günlük).
  static const int extraSpinsPerDay = 5;

  /// SADECE GELİŞTİRME: true yapılırsa ödüllü reklam beklemeden ödül verilir.
  static const bool devGrantRewardsWithoutAd = false;

  // ------------------------------------------------------------------
  // EKONOMİ (coin fiyatları ve reklam ödülleri)
  // ------------------------------------------------------------------
  static const int undoPackQty = 3;
  static const int undoPackCost = 45;
  static const int hintPackQty = 2;
  static const int hintPackCost = 80;
  static const int addTubeCost = 120;

  /// Mağazada "reklam izle" ile kazanılan coin.
  static const int adCoinReward = 50;

  // ------------------------------------------------------------------
  // SATIN ALMA
  // ------------------------------------------------------------------
  static const String removeAdsProductId = 'remove_ads';

  // ------------------------------------------------------------------
  // GENEL
  // ------------------------------------------------------------------
  static const String appName = 'Neon Tüp';
  static const String privacyPolicyUrl = 'https://example.com/neon-tup/gizlilik';

  /// Android paket adı. android/app/build.gradle.kts içindeki applicationId ile aynı olmalı.
  static const String packageId = 'com.serhat.neontup';

  static const String version = '1.0.0';
}
