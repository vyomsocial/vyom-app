import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Server-backed subscription entitlement model.
class VyomEntitlement {
  const VyomEntitlement({
    required this.tier,
    required this.status,
    required this.isActive,
    this.productId,
    this.expiresAt,
  });

  factory VyomEntitlement.free() =>
      const VyomEntitlement(tier: 'free', status: 'inactive', isActive: false);

  final String tier;
  final String status;
  final bool isActive;
  final String? productId;
  final DateTime? expiresAt;
}

/// Manages server-side entitlement reads and Google Play Billing integration hooks.
class BillingService extends ChangeNotifier {
  BillingService._();
  static final BillingService instance = BillingService._();

  static const bool isBillingEnabled = false;

  static const String silverProductId = 'vyom_silver_monthly';
  static const String goldProductId = 'vyom_gold_monthly';
  static const String velvetBlackProductId = 'vyom_velvet_black_monthly';

  VyomEntitlement _entitlement = VyomEntitlement.free();
  bool _isRefreshing = false;
  int _sessionEpoch = 0;

  VyomEntitlement get entitlement => _entitlement;
  bool get isPremium => _entitlement.isActive && _entitlement.tier != 'free';
  bool get isRefreshing => _isRefreshing;

  /// Clears cached entitlement state on sign-out or account switch.
  void resetSession() {
    _sessionEpoch++;
    _entitlement = VyomEntitlement.free();
    _isRefreshing = false;
    notifyListeners();
  }

  /// Refreshes the signed-in user's entitlement from Supabase (`vyom_get_my_entitlement_v1`).
  Future<VyomEntitlement> refreshEntitlement() async {
    final epoch = _sessionEpoch;
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) {
        if (epoch == _sessionEpoch) {
          _entitlement = VyomEntitlement.free();
          notifyListeners();
        }
        return _entitlement;
      }

      _isRefreshing = true;
      notifyListeners();
      final rows = await client.rpc('vyom_get_my_entitlement_v1');
      if (epoch != _sessionEpoch) return _entitlement;
      if (rows is List && rows.isNotEmpty && rows.first is Map) {
        final row = Map<String, dynamic>.from(rows.first as Map);
        _entitlement = VyomEntitlement(
          tier: row['tier']?.toString() ?? 'free',
          status: row['status']?.toString() ?? 'inactive',
          isActive: row['is_active'] == true,
          productId: row['product_id']?.toString(),
          expiresAt: DateTime.tryParse(row['expires_at']?.toString() ?? ''),
        );
      } else {
        _entitlement = VyomEntitlement.free();
      }
    } catch (e) {
      debugPrint('BillingService.refreshEntitlement failed: $e');
    } finally {
      if (epoch == _sessionEpoch) {
        _isRefreshing = false;
        notifyListeners();
      }
    }
    return _entitlement;
  }

  /// Verifies a Google Play purchase token server-side via `verify-play-purchase`.
  Future<bool> verifyPlayPurchase({
    required String productId,
    required String purchaseToken,
  }) async {
    if (!isBillingEnabled) {
      return false;
    }
    final response = await Supabase.instance.client.functions.invoke(
      'verify-play-purchase',
      body: {'productId': productId, 'purchaseToken': purchaseToken},
    );
    if (response.status == 200) {
      await refreshEntitlement();
      return true;
    }
    return false;
  }
}
