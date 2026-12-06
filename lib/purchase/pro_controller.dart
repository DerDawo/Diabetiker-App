import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../data/settings_store.dart';

/// Produkt-IDs, wie sie in der Google Play Console und App Store Connect
/// angelegt werden müssen.
class ProductIds {
  static const monthly = 'pro_monthly';
  static const yearly = 'pro_yearly';
  static const lifetime = 'pro_lifetime';

  static const all = {monthly, yearly, lifetime};
}

class ProOffer {
  const ProOffer({
    required this.id,
    required this.title,
    required this.price,
    required this.hint,
  });

  final String id;
  final String title;
  final String price;
  final String hint;
}

/// Freischaltung der Pro-Funktionen.
///
/// Abstrakt, damit Oberfläche und Tests ohne echten Store auskommen.
abstract class ProController extends ChangeNotifier {
  bool get isPro;
  bool get storeAvailable;
  List<ProOffer> get offers;
  String? get lastError;

  Future<void> buy(ProOffer offer);
  Future<void> restore();
}

/// Kauf ausschließlich über Google Play bzw. den App Store.
///
/// Es gibt keinen eigenen Server: Die Freischaltung wird aus den Käufen
/// abgeleitet, die der Store dem Gerät meldet, und lokal zwischengespeichert,
/// damit die App auch offline Pro bleibt.
class StoreProController extends ProController {
  StoreProController(this._store, {InAppPurchase? iap})
    : _iap = iap ?? InAppPurchase.instance {
    _isPro = _store.cachedPro;
  }

  final SettingsStore _store;
  final InAppPurchase _iap;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  final Map<String, ProductDetails> _products = {};

  bool _isPro = false;
  bool _available = false;
  String? _lastError;

  @override
  bool get isPro => _isPro;
  @override
  bool get storeAvailable => _available;
  @override
  String? get lastError => _lastError;

  @override
  List<ProOffer> get offers {
    const order = [ProductIds.yearly, ProductIds.monthly, ProductIds.lifetime];
    const hints = {
      ProductIds.monthly: 'Monatlich kündbar',
      ProductIds.yearly: 'Günstigste Option im Abo',
      ProductIds.lifetime: 'Einmal zahlen, für immer nutzen',
    };
    return [
      for (final id in order)
        if (_products[id] case final p?)
          ProOffer(id: id, title: p.title, price: p.price, hint: hints[id]!),
    ];
  }

  Future<void> init() async {
    _available = await _iap.isAvailable();
    if (!_available) {
      notifyListeners();
      return;
    }
    _sub = _iap.purchaseStream.listen(
      _onPurchases,
      onError: (Object e) {
        _lastError = '$e';
        notifyListeners();
      },
    );
    final response = await _iap.queryProductDetails(ProductIds.all);
    for (final p in response.productDetails) {
      _products[p.id] = p;
    }
    notifyListeners();
    // Holt bestehende Käufe erneut, z. B. nach Neuinstallation.
    await _iap.restorePurchases();
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (ProductIds.all.contains(p.productID)) await _setPro(true);
        case PurchaseStatus.error:
          _lastError = p.error?.message;
        case PurchaseStatus.pending:
        case PurchaseStatus.canceled:
          break;
      }
      if (p.pendingCompletePurchase) {
        await _iap.completePurchase(p);
      }
    }
    notifyListeners();
  }

  Future<void> _setPro(bool value) async {
    _isPro = value;
    await _store.setCachedPro(value);
  }

  @override
  Future<void> buy(ProOffer offer) async {
    final product = _products[offer.id];
    if (product == null) return;
    _lastError = null;
    // Abos und der Lifetime-Kauf laufen im Plugin beide über
    // buyNonConsumable; der Store unterscheidet anhand der Produktart.
    await _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: product),
    );
  }

  @override
  Future<void> restore() => _iap.restorePurchases();

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
