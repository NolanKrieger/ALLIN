import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'iap_service.dart';
import 'user_service.dart';
import 'user_preferences.dart';

typedef PurchaseResultCallback = void Function(PurchaseResult result);

enum PurchaseOutcome { success, cancelled, error, pending, unavailable }

class PurchaseResult {
  final PurchaseOutcome outcome;
  final String productId;
  final String? error;
  final int? chipsDelta;
  final int? gemsDelta;

  const PurchaseResult({
    required this.outcome,
    required this.productId,
    this.error,
    this.chipsDelta,
    this.gemsDelta,
  });
}

/// Singleton that manages all App Store / Play Store purchases.
/// Call [PurchaseService.instance.init()] once at startup.
class PurchaseService {
  PurchaseService._();
  static final PurchaseService instance = PurchaseService._();

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  final Map<String, ProductDetails> _products = {};
  bool _available = false;
  bool _initialized = false;

  final StreamController<PurchaseResult> _resultController =
      StreamController<PurchaseResult>.broadcast();
  Stream<PurchaseResult> get results => _resultController.stream;

  bool get isAvailable => _available;
  Map<String, ProductDetails> get products => Map.unmodifiable(_products);

  /// IAP is only supported on iOS/Android builds. Web/desktop are no-ops.
  bool get _platformSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    if (!_platformSupported) {
      debugPrint('[IAP] Platform not supported — purchases disabled');
      return;
    }

    _available = await _iap.isAvailable();
    if (!_available) {
      debugPrint('[IAP] Store not available');
      return;
    }

    _sub = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onDone: () => _sub?.cancel(),
      onError: (e) => debugPrint('[IAP] Stream error: $e'),
    );

    await _loadProducts();
  }

  Future<void> _loadProducts() async {
    final response = await _iap.queryProductDetails(IAPProducts.all.toSet());
    if (response.error != null) {
      debugPrint('[IAP] Product query error: ${response.error}');
    }
    if (response.notFoundIDs.isNotEmpty) {
      debugPrint('[IAP] Products not found in store: ${response.notFoundIDs}');
    }
    _products.clear();
    for (final p in response.productDetails) {
      _products[p.id] = p;
    }
    debugPrint('[IAP] Loaded ${_products.length} products');
  }

  /// Get the localized price string for a product, or a fallback.
  String priceFor(String productId, {String fallback = ''}) {
    return _products[productId]?.price ?? fallback;
  }

  /// Kick off a purchase. Result is delivered via [results] stream.
  /// Returns false immediately if the store is unavailable.
  Future<bool> buy(String productId) async {
    if (!_platformSupported) {
      _resultController.add(PurchaseResult(
        outcome: PurchaseOutcome.unavailable,
        productId: productId,
        error: 'In-app purchases are only available on mobile',
      ));
      return false;
    }

    if (!_available) {
      _resultController.add(PurchaseResult(
        outcome: PurchaseOutcome.unavailable,
        productId: productId,
        error: 'Store is unavailable',
      ));
      return false;
    }

    final product = _products[productId];
    if (product == null) {
      _resultController.add(PurchaseResult(
        outcome: PurchaseOutcome.error,
        productId: productId,
        error: 'Product not loaded',
      ));
      return false;
    }

    final param = PurchaseParam(productDetails: product);
    final isNonConsumable = IAPProducts.nonConsumables.contains(productId);

    if (isNonConsumable) {
      return _iap.buyNonConsumable(purchaseParam: param);
    }
    return _iap.buyConsumable(purchaseParam: param);
  }

  Future<void> restorePurchases() async {
    if (!_platformSupported || !_available) return;
    await _iap.restorePurchases();
  }

  Future<void> _onPurchaseUpdate(List<PurchaseDetails> updates) async {
    for (final p in updates) {
      switch (p.status) {
        case PurchaseStatus.pending:
          _resultController.add(PurchaseResult(
            outcome: PurchaseOutcome.pending,
            productId: p.productID,
          ));
          break;

        case PurchaseStatus.canceled:
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          _resultController.add(PurchaseResult(
            outcome: PurchaseOutcome.cancelled,
            productId: p.productID,
          ));
          break;

        case PurchaseStatus.error:
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          _resultController.add(PurchaseResult(
            outcome: PurchaseOutcome.error,
            productId: p.productID,
            error: p.error?.message ?? 'Unknown error',
          ));
          break;

        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          final result = await _deliverPurchase(p);
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          _resultController.add(result);
          break;
      }
    }
  }

  Future<PurchaseResult> _deliverPurchase(PurchaseDetails p) async {
    // TODO: server-side receipt validation via /api/iap/verify before crediting.
    // For now, we trust the local store; swap to server verify once creds exist.
    final reward = IAPProducts.getReward(p.productID);
    final chips = reward['chips'];
    final gems = reward['gems'];

    try {
      if (chips != null && chips > 0) {
        await UserService().addChips(chips);
      }
      if (gems != null && gems > 0) {
        await UserService().addGems(gems);
      }
      if (p.productID == IAPProducts.proPass) {
        await UserService().setProPass(true);
      }

      return PurchaseResult(
        outcome: PurchaseOutcome.success,
        productId: p.productID,
        chipsDelta: chips,
        gemsDelta: gems,
      );
    } catch (e) {
      debugPrint('[IAP] Deliver failed: $e');
      // Retry locally so the user isn't charged without value.
      if (chips != null && chips > 0) await UserPreferences.addChips(chips);
      if (gems != null && gems > 0) await UserPreferences.addGems(gems);
      return PurchaseResult(
        outcome: PurchaseOutcome.success,
        productId: p.productID,
        chipsDelta: chips,
        gemsDelta: gems,
      );
    }
  }

  void dispose() {
    _sub?.cancel();
    _resultController.close();
  }
}
