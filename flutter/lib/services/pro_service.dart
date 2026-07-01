import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

/// Manages the one-time "Pro" unlock via StoreKit / Google Play Billing.
///
/// Pro is a single **non-consumable** product. Once purchased it is restored
/// for free on reinstall / new device (Apple requires a "Restore Purchases"
/// affordance for non-consumables — see [restorePurchases]).
class ProService extends ChangeNotifier {
  ProService._();
  static final ProService instance = ProService._();

  /// Must match the product ID created in App Store Connect / Play Console.
  static const String proProductId = 'com.leeminki.calibrationCalculator.pro';
  static const String _prefKey = 'pro_unlocked';

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  bool _isPro = false;

  /// Whether the user has unlocked Pro features.
  bool get isPro => _isPro;

  bool _storeAvailable = false;

  /// Whether the platform store is reachable (false on simulators without a
  /// signed-in sandbox account, or when offline).
  bool get storeAvailable => _storeAvailable;

  ProductDetails? _product;
  ProductDetails? get product => _product;

  /// Localized price string (e.g. "₩14,000", "$12.99"). Empty until loaded.
  String get priceLabel => _product?.price ?? '';

  bool _purchasePending = false;
  bool get purchasePending => _purchasePending;

  String? _lastError;
  String? get lastError => _lastError;

  Future<void> initialize() async {
    // Free flavor: unlock everything, never touch the store.
    if (!kIapEnabled) {
      _isPro = true;
      notifyListeners();
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    _isPro = prefs.getBool(_prefKey) ?? false;
    notifyListeners();

    _storeAvailable = await _iap.isAvailable();
    if (!_storeAvailable) return;

    _sub = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onError: (Object e) => _lastError = e.toString(),
    );

    await _loadProduct();
  }

  Future<void> _loadProduct() async {
    final resp = await _iap.queryProductDetails({proProductId});
    if (resp.productDetails.isNotEmpty) {
      _product = resp.productDetails.first;
      notifyListeners();
    }
  }

  /// Kicks off the purchase flow. No-op if already Pro or product unavailable.
  Future<void> buyPro() async {
    if (_isPro || _product == null) return;
    _lastError = null;
    _purchasePending = true;
    notifyListeners();
    await _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: _product!),
    );
  }

  /// Restores a previously purchased Pro entitlement.
  Future<void> restorePurchases() async {
    _lastError = null;
    await _iap.restorePurchases();
  }

  Future<void> _onPurchaseUpdate(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (p.productID != ProService.proProductId) {
        if (p.pendingCompletePurchase) await _iap.completePurchase(p);
        continue;
      }
      switch (p.status) {
        case PurchaseStatus.pending:
          _purchasePending = true;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _grantPro();
          _purchasePending = false;
        case PurchaseStatus.error:
          _lastError = p.error?.message ?? 'Purchase failed';
          _purchasePending = false;
        case PurchaseStatus.canceled:
          _purchasePending = false;
      }
      if (p.pendingCompletePurchase) {
        await _iap.completePurchase(p);
      }
      notifyListeners();
    }
  }

  Future<void> _grantPro() async {
    _isPro = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, true);
    notifyListeners();
  }

  /// DEBUG-only: toggle Pro without a real purchase, for local testing.
  Future<void> debugSetPro(bool value) async {
    if (!kDebugMode) return;
    _isPro = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, value);
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
