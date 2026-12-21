import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum BillingPurchaseState {
  idle,
  launching,
  pending,
  verifying,
  purchased,
  restored,
  cancelled,
  failed,
}

enum VyomPlusTier { free, essential, pro, elite }

class VyomPlusOffer {
  const VyomPlusOffer({
    required this.tier,
    required this.basePlanId,
    required this.offerToken,
    required this.formattedPrice,
    required this.productDetails,
    this.offerId,
    this.hasFreeTrial = false,
    this.trialDays = 0,
  });

  final VyomPlusTier tier;
  final String basePlanId;
  final String? offerId;
  final String offerToken;
  final String formattedPrice;
  final bool hasFreeTrial;
  final int trialDays;
  final ProductDetails productDetails;
}

class VyomEntitlement {
  const VyomEntitlement({
    required this.tier,
    required this.status,
    required this.isActive,
    this.productId,
    this.basePlanId,
    this.offerId,
    this.expiresAt,
    this.autoRenewing = false,
    this.isTrial = false,
    this.trialStartedAt,
    this.trialEndsAt,
    this.hasUsedTrial = false,
    this.profileBoostCredits = 0,
    this.callCredits = 0,
    this.canApplyForVerifiedBadgeOverride,
  });

  factory VyomEntitlement.free() =>
      const VyomEntitlement(tier: 'free', status: 'inactive', isActive: false);

  factory VyomEntitlement.fromRow(Map<String, dynamic> row, {DateTime? now}) {
    final status = row['status']?.toString() ?? 'inactive';
    final expiry = DateTime.tryParse(row['expires_at']?.toString() ?? '');
    final hasNotExpired =
        expiry == null || expiry.isAfter(now ?? DateTime.now());
    final statusAllowsAccess = const {
      'active',
      'cancelled',
      'grace_period',
    }.contains(status);

    return VyomEntitlement(
      tier: row['tier']?.toString() ?? 'free',
      status: status,
      isActive: row['is_active'] == true && hasNotExpired && statusAllowsAccess,
      productId: row['product_id']?.toString(),
      basePlanId: row['base_plan_id']?.toString(),
      offerId: row['offer_id']?.toString(),
      expiresAt: expiry,
      autoRenewing: row['auto_renewing'] == true,
      isTrial: row['is_trial'] == true,
      trialStartedAt: DateTime.tryParse(
        row['trial_started_at']?.toString() ?? '',
      ),
      trialEndsAt: DateTime.tryParse(row['trial_ends_at']?.toString() ?? ''),
      hasUsedTrial: row['has_used_trial'] == true,
      profileBoostCredits: _nonNegativeInt(row['profile_boost_credits']),
      callCredits: _nonNegativeInt(row['call_credits']),
      canApplyForVerifiedBadgeOverride:
          row['can_apply_for_verified_badge'] is bool
          ? row['can_apply_for_verified_badge'] as bool
          : null,
    );
  }

  final String tier;
  final String status;
  final bool isActive;
  final String? productId;
  final String? basePlanId;
  final String? offerId;
  final DateTime? expiresAt;
  final bool autoRenewing;
  final bool isTrial;
  final DateTime? trialStartedAt;
  final DateTime? trialEndsAt;
  final bool hasUsedTrial;
  final int profileBoostCredits;
  final int callCredits;
  final bool? canApplyForVerifiedBadgeOverride;

  VyomPlusTier get plusTier {
    if (!isActive) return VyomPlusTier.free;
    switch (tier) {
      case 'essential':
        return VyomPlusTier.essential;
      case 'pro':
      case 'premium':
      case 'gold':
      case 'silver':
        return VyomPlusTier.pro;
      case 'elite':
      case 'velvet_black':
        return VyomPlusTier.elite;
      default:
        return VyomPlusTier.free;
    }
  }

  bool get isEssential => plusTier == VyomPlusTier.essential;
  bool get isPro => plusTier == VyomPlusTier.pro;
  bool get isElite => plusTier == VyomPlusTier.elite;
  bool get isPlusActive => plusTier != VyomPlusTier.free;
  bool get isPremium => isPlusActive;
  bool get canApplyForVerifiedBadge =>
      canApplyForVerifiedBadgeOverride ??
      (isActive &&
          const {'pro', 'elite', 'velvet_black'}.contains(tier));

  String get tierDisplayName {
    switch (plusTier) {
      case VyomPlusTier.essential:
        return 'VYOM Plus Essential';
      case VyomPlusTier.pro:
        return 'VYOM Plus Pro';
      case VyomPlusTier.elite:
        return 'VYOM Plus Elite';
      case VyomPlusTier.free:
        return 'Free';
    }
  }

  static int _nonNegativeInt(Object? value) {
    final parsed = value is int ? value : int.tryParse(value?.toString() ?? '');
    return parsed == null || parsed < 0 ? 0 : parsed;
  }
}

/// Google Play purchases are verified by Supabase before any entitlement is
/// exposed to the UI. Consumable purchases are consumed by the server only
/// after Google confirms the purchase.
class BillingService extends ChangeNotifier {
  BillingService._();
  static final BillingService instance = BillingService._();

  static const bool isBillingEnabled = true;
  static const String premiumProductId = 'vyom_premium';
  static const String essentialBasePlanId = 'essential-149';
  static const String proBasePlanId = 'pro-499';
  static const String eliteBasePlanId = 'elite-799';
  static const String profileBoostProductId = 'vyom_profile_boost';
  static const String callCreditsProductId = 'vyom_call_credits';

  final List<ProductDetails> _allProductDetails = [];

  static const Set<String> productIds = {
    premiumProductId,
    profileBoostProductId,
    callCreditsProductId,
  };

  static bool isSubscriptionProduct(String productId) =>
      productId == premiumProductId;

  static bool isConsumableProduct(String productId) =>
      productId == profileBoostProductId || productId == callCreditsProductId;

  static BillingPurchaseState stateForStoreStatus(PurchaseStatus status) {
    switch (status) {
      case PurchaseStatus.pending:
        return BillingPurchaseState.pending;
      case PurchaseStatus.purchased:
        return BillingPurchaseState.verifying;
      case PurchaseStatus.restored:
        return BillingPurchaseState.verifying;
      case PurchaseStatus.canceled:
        return BillingPurchaseState.cancelled;
      case PurchaseStatus.error:
        return BillingPurchaseState.failed;
    }
  }

  InAppPurchase get _store => InAppPurchase.instance;

  SupabaseClient? get _supabaseClientOrNull {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  final Map<String, ProductDetails> _products = {};
  final Map<String, BillingPurchaseState> _purchaseStates = {};
  final Set<String> _processingTokens = {};

  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  StreamSubscription<AuthState>? _authSubscription;
  VyomEntitlement _entitlement = VyomEntitlement.free();
  String? _activeUserId;
  bool _isInitialized = false;
  bool _isInitializing = false;
  bool _isRefreshing = false;
  bool _isRestoring = false;
  bool _isStoreAvailable = false;
  String? _lastError;
  int _sessionEpoch = 0;

  VyomEntitlement get entitlement => _entitlement;
  bool get isPremium => _entitlement.isPremium;
  bool get isRefreshing => _isRefreshing;
  bool get isRestoring => _isRestoring;
  bool get isStoreAvailable => _isStoreAvailable;
  String? get lastError => _lastError;
  List<ProductDetails> get products => productIds
      .map((id) => _products[id])
      .whereType<ProductDetails>()
      .toList(growable: false);

  ProductDetails? productFor(String productId) => _products[productId];

  BillingPurchaseState purchaseStateFor(String productId) =>
      _purchaseStates[productId] ?? BillingPurchaseState.idle;

  /// Starts listening before querying products so Play can replay transactions
  /// from an earlier app session and the server can reconcile them.
  Future<void> initialize() async {
    if (_isInitialized || _isInitializing) return;
    _isInitializing = true;
    final client = _supabaseClientOrNull;
    if (client == null) {
      _isInitializing = false;
      return;
    }
    _activeUserId = client.auth.currentUser?.id;
    _authSubscription ??= client.auth.onAuthStateChange.listen(
      _handleAuthStateChange,
    );
    _purchaseSubscription ??= _store.purchaseStream.listen(
      _onPurchaseUpdates,
      onError: (Object error, StackTrace stackTrace) {
        _setError('Google Play purchase updates failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      },
    );

    try {
      _isStoreAvailable = await _store.isAvailable();
      if (!_isStoreAvailable) {
        _setError('Google Play Billing is unavailable on this device.');
        return;
      }
      await refreshProducts();
      await refreshEntitlement();
      _isInitialized = true;
    } catch (error, stackTrace) {
      _setError('Billing initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> refreshProducts() async {
    final response = await _store.queryProductDetails(productIds);
    if (response.error != null) {
      throw StateError(
        'Google Play product lookup failed: ${response.error!.message}',
      );
    }
    _products.clear();
    _allProductDetails
      ..clear()
      ..addAll(response.productDetails);
    for (final product in response.productDetails) {
      _products.putIfAbsent(product.id, () => product);
    }
    final missing = productIds.difference(
      response.productDetails.map((product) => product.id).toSet(),
    );
    if (missing.isNotEmpty) {
      _lastError =
          'These products are not available in Google Play: ${missing.join(', ')}';
    } else {
      _lastError = null;
    }
    notifyListeners();
  }

  /// Reads only server-verified entitlements. A failed request clears access
  /// locally rather than treating stale or client-provided data as success.
  Future<VyomEntitlement> refreshEntitlement() async {
    final epoch = _sessionEpoch;
    final client = _supabaseClientOrNull;
    if (client == null || client.auth.currentUser == null) {
      if (epoch == _sessionEpoch) {
        _entitlement = VyomEntitlement.free();
        notifyListeners();
      }
      return _entitlement;
    }

    _isRefreshing = true;
    notifyListeners();
    try {
      final raw = await client.rpc('vyom_get_my_entitlement_v1');
      if (epoch != _sessionEpoch || client.auth.currentUser == null) {
        return _entitlement;
      }
      Map<String, dynamic>? rowMap;
      if (raw is Map) {
        rowMap = Map<String, dynamic>.from(raw);
      } else if (raw is List && raw.isNotEmpty && raw.first is Map) {
        rowMap = Map<String, dynamic>.from(raw.first as Map);
      }
      if (rowMap == null) {
        throw StateError('Entitlement response was empty or malformed.');
      }
      _entitlement = VyomEntitlement.fromRow(rowMap);
      _lastError = null;
      return _entitlement;
    } catch (error, stackTrace) {
      if (epoch == _sessionEpoch) {
        _entitlement = VyomEntitlement.free();
        _lastError = 'Could not verify your Play entitlement: $error';
      }
      debugPrint('BillingService.refreshEntitlement failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    } finally {
      if (epoch == _sessionEpoch) {
        _isRefreshing = false;
        notifyListeners();
      }
    }
  }

  static VyomPlusTier tierForBasePlanId(String basePlanId) {
    switch (basePlanId) {
      case essentialBasePlanId:
        return VyomPlusTier.essential;
      case proBasePlanId:
        return VyomPlusTier.pro;
      case eliteBasePlanId:
        return VyomPlusTier.elite;
      default:
        return VyomPlusTier.free;
    }
  }

  /// Returns Google Play subscription offers for [basePlanId] from queried
  /// [GooglePlayProductDetails], preferring a 7-day free trial offer only when
  /// Google Play returns one and the user's account has not consumed a trial.
  VyomPlusOffer? offerForBasePlan(
    String basePlanId, {
    bool preferTrial = true,
  }) {
    final allowTrial = preferTrial && !_entitlement.hasUsedTrial;
    VyomPlusOffer? paidFallback;
    for (final details in _allProductDetails) {
      if (details.id != premiumProductId) continue;
      if (details is! GooglePlayProductDetails) continue;
      final subIndex = details.subscriptionIndex;
      final offers = details.productDetails.subscriptionOfferDetails;
      if (subIndex == null || offers == null || subIndex >= offers.length) {
        continue;
      }
      final offer = offers[subIndex];
      if (offer.basePlanId != basePlanId) continue;
      final phases = offer.pricingPhases;
      final hasFreePhase = phases.any((p) => p.priceAmountMicros == 0);
      final renewalPhase = phases.lastWhere(
        (p) => p.priceAmountMicros > 0,
        orElse: () => phases.first,
      );
      final parsedOffer = VyomPlusOffer(
        tier: tierForBasePlanId(basePlanId),
        basePlanId: basePlanId,
        offerId: offer.offerId,
        offerToken: offer.offerIdToken,
        formattedPrice: renewalPhase.formattedPrice,
        hasFreeTrial: hasFreePhase,
        trialDays: hasFreePhase ? 7 : 0,
        productDetails: details,
      );
      if (hasFreePhase && allowTrial) {
        return parsedOffer;
      }
      if (!hasFreePhase) {
        paidFallback ??= parsedOffer;
      }
    }
    return paidFallback;
  }

  Future<void> purchasePlusPlan({
    required String basePlanId,
    bool useFreeTrialIfEligible = true,
  }) async {
    final offer = offerForBasePlan(
      basePlanId,
      preferTrial: useFreeTrialIfEligible,
    );
    if (offer != null) {
      return purchaseProduct(
        premiumProductId,
        overrideDetails: offer.productDetails,
        overrideOfferToken: offer.offerToken,
      );
    }
    return purchaseProduct(premiumProductId);
  }

  Future<void> purchaseProduct(
    String productId, {
    ProductDetails? overrideDetails,
    String? overrideOfferToken,
  }) async {
    if (!productIds.contains(productId)) {
      throw ArgumentError.value(
        productId,
        'productId',
        'Unknown Play product.',
      );
    }
    await initialize();
    if (!_isStoreAvailable) {
      throw StateError(_lastError ?? 'Google Play Billing is unavailable.');
    }
    final product = overrideDetails ?? _products[productId];
    if (product == null) {
      throw StateError('Google Play does not currently offer $productId.');
    }
    await _requireAdultAccount();

    _purchaseStates[productId] = BillingPurchaseState.launching;
    _lastError = null;
    notifyListeners();

    final obfuscatedAccountId = _obfuscatedAccountId(
      Supabase.instance.client.auth.currentUser!.id,
    );
    final parameter =
        defaultTargetPlatform == TargetPlatform.android &&
            isSubscriptionProduct(productId)
        ? _googlePlaySubscriptionParam(
            product,
            obfuscatedAccountId,
            overrideOfferToken: overrideOfferToken,
          )
        : PurchaseParam(
            productDetails: product,
            applicationUserName: obfuscatedAccountId,
          );
    final launched = isConsumableProduct(productId)
        ? await _store.buyConsumable(
            purchaseParam: parameter,
            autoConsume: false,
          )
        : await _store.buyNonConsumable(purchaseParam: parameter);
    if (!launched) {
      _purchaseStates[productId] = BillingPurchaseState.failed;
      _lastError = 'Google Play did not start the purchase flow.';
      notifyListeners();
      throw StateError(
        _lastError ?? 'Google Play did not start the purchase flow.',
      );
    }
  }

  Future<void> restorePurchases() async {
    await initialize();
    if (!_isStoreAvailable) {
      throw StateError(_lastError ?? 'Google Play Billing is unavailable.');
    }
    await _requireAdultAccount();
    _isRestoring = true;
    _lastError = null;
    notifyListeners();
    try {
      await _store.restorePurchases(
        applicationUserName: _obfuscatedAccountId(
          Supabase.instance.client.auth.currentUser!.id,
        ),
      );
    } catch (error, stackTrace) {
      _lastError = 'Could not restore purchases: $error';
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    } finally {
      _isRestoring = false;
      notifyListeners();
    }
  }

  Future<bool> consumeCredit(String productId) async {
    if (!isConsumableProduct(productId)) {
      throw ArgumentError.value(
        productId,
        'productId',
        'Only consumable Play products can be consumed.',
      );
    }
    final client = _supabaseClientOrNull;
    if (client == null || client.auth.currentUser == null) {
      throw StateError('Sign in before using a purchased credit.');
    }
    final response = await client.rpc(
      'vyom_consume_billing_credit_v1',
      params: {'p_product_id': productId},
    );
    if (response is! Map || response['consumed'] != true) {
      throw StateError('Credit could not be consumed.');
    }
    await refreshEntitlement();
    return true;
  }

  /// Called on sign-out/account switch so no cached user's premium state leaks.
  void resetSession() {
    _sessionEpoch++;
    _activeUserId = _supabaseClientOrNull?.auth.currentUser?.id;
    _entitlement = VyomEntitlement.free();
    _isRefreshing = false;
    _lastError = null;
    _purchaseStates.clear();
    notifyListeners();
  }

  void _handleAuthStateChange(AuthState authState) {
    final nextUserId = authState.session?.user.id;
    if (_activeUserId == nextUserId) return;

    _activeUserId = nextUserId;
    resetSession();
    if (nextUserId != null && _isInitialized) {
      unawaited(
        refreshEntitlement().then<void>(
          (_) {},
          onError: (Object error, StackTrace stackTrace) {
            debugPrint(
              'Billing entitlement refresh after sign-in failed: $error',
            );
            debugPrintStack(stackTrace: stackTrace);
          },
        ),
      );
    }
  }

  Future<void> _requireAdultAccount() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in before purchasing a Play product.');
    }
    final profile = await client
        .from('user_profiles')
        .select('account_eligibility,age_tier')
        .eq('user_id', userId)
        .maybeSingle();
    if (client.auth.currentUser?.id != userId) {
      throw StateError('The signed-in account changed during purchase setup.');
    }
    if (profile?['account_eligibility'] != 'eligible_adult' ||
        profile?['age_tier'] != 'adult_18_plus') {
      throw StateError('Paid dating benefits are available to adults only.');
    }
  }

  String _obfuscatedAccountId(String userId) =>
      sha256.convert(utf8.encode('vyom-play-account:$userId')).toString();

  GooglePlayPurchaseParam _googlePlaySubscriptionParam(
    ProductDetails product,
    String obfuscatedAccountId, {
    String? overrideOfferToken,
  }) {
    final token = overrideOfferToken ??
        (product is GooglePlayProductDetails ? product.offerToken : null);
    if (product is! GooglePlayProductDetails || token == null) {
      throw StateError(
        'Google Play did not return an eligible subscription offer.',
      );
    }
    return GooglePlayPurchaseParam(
      productDetails: product,
      applicationUserName: obfuscatedAccountId,
      offerToken: token,
    );
  }

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      final state = stateForStoreStatus(purchase.status);
      if (purchase.status == PurchaseStatus.pending) {
        _purchaseStates[purchase.productID] = state;
        notifyListeners();
        continue;
      }
      if (purchase.status == PurchaseStatus.error) {
        _purchaseStates[purchase.productID] = state;
        _lastError = purchase.error?.message ?? 'Google Play purchase failed.';
        notifyListeners();
        continue;
      }
      if (purchase.status == PurchaseStatus.canceled) {
        _purchaseStates[purchase.productID] = state;
        _lastError = 'Purchase was cancelled.';
        notifyListeners();
        continue;
      }
      if (purchase.status != PurchaseStatus.purchased &&
          purchase.status != PurchaseStatus.restored) {
        continue;
      }

      await _verifyAndDeliver(purchase);
    }
  }

  Future<void> _verifyAndDeliver(PurchaseDetails purchase) async {
    final productId = purchase.productID;
    final purchaseToken = purchase.verificationData.serverVerificationData
        .trim();
    if (!productIds.contains(productId) || purchaseToken.isEmpty) {
      _purchaseStates[productId] = BillingPurchaseState.failed;
      _lastError = 'Google Play returned an invalid purchase token.';
      notifyListeners();
      return;
    }
    if (!_processingTokens.add(purchaseToken)) return;

    final successfulState = purchase.status == PurchaseStatus.restored
        ? BillingPurchaseState.restored
        : BillingPurchaseState.purchased;
    _purchaseStates[productId] = BillingPurchaseState.verifying;
    notifyListeners();
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) {
        throw StateError('Sign in to verify this Google Play purchase.');
      }
      await _requireAdultAccount();
      final response = await client.functions.invoke(
        'verify-play-purchase',
        body: {'productId': productId, 'purchaseToken': purchaseToken},
      );
      if (client.auth.currentUser?.id != userId) {
        throw StateError('The signed-in account changed during verification.');
      }
      final data = response.data;
      if (response.status != 200 ||
          data is! Map ||
          data['verified'] != true ||
          data['productId'] != productId) {
        final message = data is Map ? data['error']?.toString() : null;
        throw StateError(
          message ?? 'Google Play could not verify this purchase.',
        );
      }

      final updated = await refreshEntitlement();
      final granted = data['granted'] == true;
      if (purchase.status == PurchaseStatus.purchased &&
          isSubscriptionProduct(productId) &&
          (!updated.isPremium || updated.productId != productId)) {
        throw StateError(
          'The server verified the transaction but did not activate Premium.',
        );
      }
      if (productId == profileBoostProductId &&
          granted &&
          updated.profileBoostCredits < 1) {
        throw StateError('The server did not grant a verified profile boost.');
      }
      if (productId == callCreditsProductId &&
          granted &&
          updated.callCredits < 1) {
        throw StateError('The server did not grant verified call credits.');
      }
      _purchaseStates[productId] = successfulState;
      _lastError = null;
      notifyListeners();

      if (purchase.pendingCompletePurchase) {
        try {
          await _store.completePurchase(purchase);
        } catch (error, stackTrace) {
          _lastError =
              'Purchase verified, but Play completion is pending: $error';
          debugPrintStack(stackTrace: stackTrace);
          notifyListeners();
        }
      }
    } catch (error, stackTrace) {
      _purchaseStates[productId] = BillingPurchaseState.failed;
      _lastError = 'Purchase was not activated: $error';
      debugPrint('BillingService purchase verification failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      notifyListeners();
    } finally {
      _processingTokens.remove(purchaseToken);
    }
  }

  void _setError(String message) {
    _lastError = message;
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_purchaseSubscription?.cancel());
    unawaited(_authSubscription?.cancel());
    super.dispose();
  }
}
