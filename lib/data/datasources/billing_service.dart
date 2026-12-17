import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../core/constants/app_constants.dart';
import 'cloud_wallet_service.dart';

class BillingProductInfo {
  const BillingProductInfo({
    required this.id,
    required this.title,
    required this.priceLabel,
    required this.isSubscription,
    this.isStoreAvailable = false,
  });

  final String id;
  final String title;
  final String priceLabel;
  final bool isSubscription;
  final bool isStoreAvailable;
}

enum BillingUpdateStatus { pending, purchased, restored, canceled, error }

class BillingUpdateEvent {
  const BillingUpdateEvent({
    required this.status,
    this.productId,
    this.walletSnapshot,
    this.message,
  });

  final BillingUpdateStatus status;
  final String? productId;
  final WalletSnapshotData? walletSnapshot;
  final String? message;
}

/// Google Play / App Store billing abstraction for token packs & Pro plans.
abstract interface class BillingService {
  static const Set<String> allProductIds = {
    AppConstants.iapTokens100Id,
    AppConstants.iapProMonthlyId,
    AppConstants.iapProYearlyId,
  };

  Stream<BillingUpdateEvent> get updates;

  Future<void> initialize();

  Future<List<BillingProductInfo>> loadProducts();

  Future<void> buyProduct(String productId);

  Future<void> restorePurchases();

  void dispose();
}

/// Production `in_app_purchase` implementation that verifies completed store
/// transactions server-side via [WalletService] before acknowledging.
class PlayBillingService implements BillingService {
  PlayBillingService({required this._walletService});

  final WalletService _walletService;
  final StreamController<BillingUpdateEvent> _updatesController =
      StreamController<BillingUpdateEvent>.broadcast();
  final Map<String, ProductDetails> _storeProducts = {};
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  bool _initialized = false;

  static const List<BillingProductInfo> _fallbackCatalog = [
    BillingProductInfo(
      id: AppConstants.iapTokens100Id,
      title: '100 Tokens Pack',
      priceLabel: AppConstants.tokensPack100PriceInr,
      isSubscription: false,
    ),
    BillingProductInfo(
      id: AppConstants.iapProMonthlyId,
      title: 'Monthly',
      priceLabel: '₹199',
      isSubscription: true,
    ),
    BillingProductInfo(
      id: AppConstants.iapProYearlyId,
      title: 'Yearly',
      priceLabel: '₹1,199',
      isSubscription: true,
    ),
  ];

  @override
  Stream<BillingUpdateEvent> get updates => _updatesController.stream;

  @override
  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;
    try {
      _purchaseSub = InAppPurchase.instance.purchaseStream.listen(
        _onPurchaseUpdates,
        onError: (Object error) {
          _updatesController.add(
            BillingUpdateEvent(
              status: BillingUpdateStatus.error,
              message: error.toString(),
            ),
          );
        },
      );
    } catch (e) {
      debugPrint('[CapBitzBilling] Stream init skipped: $e');
    }
  }

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          _updatesController.add(
            BillingUpdateEvent(
              status: BillingUpdateStatus.pending,
              productId: purchase.productID,
              message: 'Completing payment with Google Play...',
            ),
          );
        case PurchaseStatus.canceled:
          if (purchase.pendingCompletePurchase) {
            await InAppPurchase.instance.completePurchase(purchase);
          }
          _updatesController.add(
            BillingUpdateEvent(
              status: BillingUpdateStatus.canceled,
              productId: purchase.productID,
              message: 'Purchase canceled.',
            ),
          );
        case PurchaseStatus.error:
          if (purchase.pendingCompletePurchase) {
            await InAppPurchase.instance.completePurchase(purchase);
          }
          _updatesController.add(
            BillingUpdateEvent(
              status: BillingUpdateStatus.error,
              productId: purchase.productID,
              message: purchase.error?.message ?? 'Play Billing error.',
            ),
          );
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verifyAndComplete(purchase);
      }
    }
  }

  Future<void> _verifyAndComplete(PurchaseDetails purchase) async {
    try {
      final token =
          purchase.verificationData.serverVerificationData.trim().isNotEmpty
          ? purchase.verificationData.serverVerificationData.trim()
          : (purchase.purchaseID ??
                '${purchase.productID}_${DateTime.now().millisecondsSinceEpoch}');
      final verified = await _walletService.verifyAndApplyPurchase(
        productId: purchase.productID,
        purchaseToken: token,
      );
      if (purchase.pendingCompletePurchase) {
        await InAppPurchase.instance.completePurchase(purchase);
      }
      _updatesController.add(
        BillingUpdateEvent(
          status: purchase.status == PurchaseStatus.restored
              ? BillingUpdateStatus.restored
              : BillingUpdateStatus.purchased,
          productId: purchase.productID,
          walletSnapshot: verified.snapshot,
          message: purchase.status == PurchaseStatus.restored
              ? 'Purchases restored cleanly.'
              : purchase.productID == AppConstants.iapTokens100Id
              ? '+${AppConstants.tokensPack100Amount} tokens added to your wallet!'
              : 'CapBitz Pro activated!',
        ),
      );
    } catch (e) {
      _updatesController.add(
        BillingUpdateEvent(
          status: BillingUpdateStatus.error,
          productId: purchase.productID,
          message: e.toString().replaceFirst('Bad state: ', ''),
        ),
      );
    }
  }

  @override
  Future<List<BillingProductInfo>> loadProducts() async {
    await initialize();
    if (kIsWeb) return _fallbackCatalog;
    try {
      final available = await InAppPurchase.instance.isAvailable();
      if (!available) return _fallbackCatalog;
      final response = await InAppPurchase.instance.queryProductDetails(
        BillingService.allProductIds,
      );
      _storeProducts.clear();
      for (final p in response.productDetails) {
        _storeProducts[p.id] = p;
      }
      return [
        for (final item in _fallbackCatalog)
          if (_storeProducts[item.id] case final live?)
            BillingProductInfo(
              id: live.id,
              title: item.title,
              priceLabel: live.price,
              isSubscription: item.isSubscription,
              isStoreAvailable: true,
            )
          else
            item,
      ];
    } catch (e) {
      debugPrint('[CapBitzBilling] Product query skipped: $e');
      return _fallbackCatalog;
    }
  }

  @override
  Future<void> buyProduct(String productId) async {
    await initialize();
    var product = _storeProducts[productId];
    if (product == null) {
      await loadProducts();
      product = _storeProducts[productId];
    }
    if (product == null) {
      throw StateError(
        'Store checkout requires Play Console product ID "$productId" (active in internal/closed test or Play production).',
      );
    }

    final param = PurchaseParam(productDetails: product);
    if (productId == AppConstants.iapTokens100Id) {
      await InAppPurchase.instance.buyConsumable(purchaseParam: param);
    } else {
      await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
    }
  }

  @override
  Future<void> restorePurchases() async {
    await initialize();
    await InAppPurchase.instance.restorePurchases();
  }

  @override
  void dispose() {
    _purchaseSub?.cancel();
    _updatesController.close();
  }
}
