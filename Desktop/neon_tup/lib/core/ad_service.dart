import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' hide AppState;

import '../config.dart';
import 'app_state.dart';
import 'audio_service.dart';

/// AdMob: banner + geçiş (interstitial) + ödüllü reklam, UMP izin formu dahil.
class AdService {
  AdService._();
  static final AdService I = AdService._();

  AppState? _app;
  bool _initialized = false;
  bool _initializing = false;

  InterstitialAd? _inter;
  RewardedAd? _rewarded;
  bool _loadingInter = false;
  bool _loadingRewarded = false;

  DateTime _lastInter = DateTime.now();
  int _winsSinceInter = 0;

  bool get adsEnabled => !(_app?.adsRemoved ?? false);
  bool get ready => _initialized;
  bool get rewardedReady => _rewarded != null;

  /// Kullanıcı reklam sağlayıcısını başlatma izni verdi mi (UMP)?
  bool _canRequest = false;
  bool get canRequestAds => _canRequest;

  Future<void> init(AppState app) async {
    _app = app;
    if (_initialized || _initializing) return;
    _initializing = true;
    try {
      await _gatherConsent();
      _canRequest = await ConsentInformation.instance.canRequestAds();
      if (_canRequest) {
        await MobileAds.instance.initialize();
        _initialized = true;
        loadRewarded();
        if (adsEnabled) loadInterstitial();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Ad init error: $e');
    }
    _initializing = false;
  }

  Future<void> _gatherConsent() async {
    final c = Completer<void>();
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () {
          ConsentForm.loadAndShowConsentFormIfRequired((FormError? e) {
            if (!c.isCompleted) c.complete();
          });
        },
        (FormError e) {
          if (!c.isCompleted) c.complete();
        },
      );
      await c.future.timeout(const Duration(seconds: 15), onTimeout: () {});
    } catch (_) {}
  }

  /// Ayarlar ekranında "Reklam gizlilik seçenekleri" gösterilsin mi?
  Future<bool> privacyOptionsRequired() async {
    try {
      final s = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
      return s == PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  void showPrivacyOptions() {
    try {
      ConsentForm.showPrivacyOptionsForm((FormError? e) {});
    } catch (_) {}
  }

  // ------------------------------------------------------------------
  // Yükleme
  // ------------------------------------------------------------------
  void loadInterstitial() {
    if (!_initialized || _inter != null || _loadingInter || !adsEnabled) return;
    _loadingInter = true;
    InterstitialAd.load(
      adUnitId: Config.interstitialId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _inter = ad;
          _loadingInter = false;
        },
        onAdFailedToLoad: (LoadAdError e) {
          _inter = null;
          _loadingInter = false;
          Future.delayed(const Duration(seconds: 45), loadInterstitial);
        },
      ),
    );
  }

  void loadRewarded() {
    if (!_initialized || _rewarded != null || _loadingRewarded) return;
    _loadingRewarded = true;
    RewardedAd.load(
      adUnitId: Config.rewardedId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewarded = ad;
          _loadingRewarded = false;
        },
        onAdFailedToLoad: (LoadAdError e) {
          _rewarded = null;
          _loadingRewarded = false;
          Future.delayed(const Duration(seconds: 30), loadRewarded);
        },
      ),
    );
  }

  // ------------------------------------------------------------------
  // Ödüllü reklam
  // ------------------------------------------------------------------
  /// Ödüllü reklamı gösterir. Kullanıcı ödülü hak ettiyse true döner.
  Future<bool> showRewarded() async {
    if (Config.devGrantRewardsWithoutAd) return true;
    final ad = _rewarded;
    if (ad == null) {
      loadRewarded();
      return false;
    }
    _rewarded = null;
    final c = Completer<bool>();
    bool earned = false;
    await AudioService.I.suspend();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        loadRewarded();
        AudioService.I.resume();
        if (!c.isCompleted) c.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (a, e) {
        a.dispose();
        loadRewarded();
        AudioService.I.resume();
        if (!c.isCompleted) c.complete(false);
      },
    );
    try {
      await ad.show(onUserEarnedReward: (AdWithoutView a, RewardItem r) {
        earned = true;
      });
    } catch (_) {
      if (!c.isCompleted) c.complete(false);
    }
    return c.future;
  }

  // ------------------------------------------------------------------
  // Geçiş reklamı (seviye sonu doğal molada)
  // ------------------------------------------------------------------
  /// Seviye bitip "Sonraki" basıldığında çağır. Kurallar uygunsa reklam gösterir.
  Future<void> maybeShowInterstitial(int levelNum) async {
    if (!adsEnabled || !_initialized) return;
    _winsSinceInter++;
    if (levelNum < Config.interstitialStartLevel) return;
    if (_winsSinceInter < Config.interstitialEveryNWins) return;
    if (DateTime.now().difference(_lastInter).inSeconds < Config.interstitialMinGapSec) return;
    final ad = _inter;
    if (ad == null) {
      loadInterstitial();
      return;
    }
    _inter = null;
    _winsSinceInter = 0;
    final c = Completer<void>();
    await AudioService.I.suspend();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _lastInter = DateTime.now();
        loadInterstitial();
        AudioService.I.resume();
        if (!c.isCompleted) c.complete();
      },
      onAdFailedToShowFullScreenContent: (a, e) {
        a.dispose();
        loadInterstitial();
        AudioService.I.resume();
        if (!c.isCompleted) c.complete();
      },
    );
    try {
      await ad.show();
    } catch (_) {
      if (!c.isCompleted) c.complete();
    }
    await c.future.timeout(const Duration(seconds: 60), onTimeout: () {});
  }
}
