import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

import '../config.dart';
import 'app_state.dart';

/// "Reklamsız" tek seferlik satın alma (Google Play Faturalandırma).
class IapService {
  IapService._();
  static final IapService I = IapService._();

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  AppState? _app;

  bool available = false;
  ProductDetails? product;

  String get priceLabel => product?.price ?? '';

  Future<void> init(AppState app) async {
    _app = app;
    try {
      available = await _iap.isAvailable();
      _sub ??= _iap.purchaseStream.listen(
        _onPurchases,
        onError: (Object e) {},
      );
      if (available) {
        final r = await _iap.queryProductDetails(<String>{Config.removeAdsProductId});
        if (r.productDetails.isNotEmpty) {
          product = r.productDetails.first;
        }
      }
    } catch (_) {
      available = false;
    }
  }

  /// Satın alma ekranını açar. Ürün bulunamazsa false döner.
  Future<bool> buyRemoveAds() async {
    final p = product;
    if (!available || p == null) return false;
    try {
      return await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: p));
    } catch (_) {
      return false;
    }
  }

  Future<void> restore() async {
    try {
      await _iap.restorePurchases();
    } catch (_) {}
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      if (p.productID == Config.removeAdsProductId &&
          (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored)) {
        _app?.setAdsRemoved(true);
      }
      if (p.pendingCompletePurchase) {
        try {
          await _iap.completePurchase(p);
        } catch (_) {}
      }
    }
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}
