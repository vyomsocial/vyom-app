import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:vyom/core/services/billing_service.dart';

void main() {
  group('Batch E Billing & Entitlements', () {
    test('BillingService defaults to free inactive entitlement', () {
      final ent = BillingService.instance.entitlement;
      expect(ent.tier, 'free');
      expect(ent.isActive, isFalse);
      expect(BillingService.instance.isPremium, isFalse);
    });

    test('Play products are separated into subscription and consumables', () {
      expect(
        BillingService.isSubscriptionProduct(BillingService.premiumProductId),
        isTrue,
      );
      expect(
        BillingService.isConsumableProduct(
          BillingService.profileBoostProductId,
        ),
        isTrue,
      );
      expect(
        BillingService.isConsumableProduct(BillingService.callCreditsProductId),
        isTrue,
      );
      expect(
        BillingService.productIds,
        containsAll([
          'vyom_premium',
          'vyom_profile_boost',
          'vyom_call_credits',
        ]),
      );
    });

    test('store purchase state maps cancellation and restoration safely', () {
      expect(
        BillingService.stateForStoreStatus(PurchaseStatus.pending),
        BillingPurchaseState.pending,
      );
      expect(
        BillingService.stateForStoreStatus(PurchaseStatus.purchased),
        BillingPurchaseState.verifying,
      );
      expect(
        BillingService.stateForStoreStatus(PurchaseStatus.restored),
        BillingPurchaseState.verifying,
      );
      expect(
        BillingService.stateForStoreStatus(PurchaseStatus.canceled),
        BillingPurchaseState.cancelled,
      );
      expect(
        BillingService.stateForStoreStatus(PurchaseStatus.error),
        BillingPurchaseState.failed,
      );
    });

    test(
      'expired, refunded and canceled entitlements never unlock forever',
      () {
        final future = DateTime.utc(2027, 1, 1);
        final now = DateTime.utc(2026, 12, 20);
        final cancelled = VyomEntitlement.fromRow({
          'tier': 'premium',
          'status': 'cancelled',
          'is_active': true,
          'expires_at': future.toIso8601String(),
        }, now: now);
        final expired = VyomEntitlement.fromRow({
          'tier': 'premium',
          'status': 'expired',
          'is_active': true,
          'expires_at': DateTime.utc(2026, 12, 19).toIso8601String(),
        }, now: now);
        final refunded = VyomEntitlement.fromRow({
          'tier': 'premium',
          'status': 'refunded',
          'is_active': true,
          'expires_at': future.toIso8601String(),
        }, now: now);

        expect(cancelled.isPremium, isTrue);
        expect(cancelled.autoRenewing, isFalse);
        expect(expired.isPremium, isFalse);
        expect(refunded.isPremium, isFalse);
      },
    );

    test('additive Play migration extends existing entitlements', () {
      final sql = File(
        'supabase/migrations/20261220120000_google_play_billing.sql',
      ).readAsStringSync();
      expect(sql.contains('ALTER TABLE public.user_entitlements'), isTrue);
      expect(
        sql.contains(
          'CREATE OR REPLACE FUNCTION public.vyom_record_play_purchase_v1',
        ),
        isTrue,
      );
      expect(
        sql.contains(
          'DROP FUNCTION IF EXISTS public.vyom_get_my_entitlement_v1();',
        ),
        isTrue,
      );
      expect(
        sql.contains('CREATE TABLE IF NOT EXISTS public.play_purchase_records'),
        isTrue,
      );
    });

    test('consumeCredit rejects non-consumable products', () async {
      await expectLater(
        () => BillingService.instance.consumeCredit(
          BillingService.premiumProductId,
        ),
        throwsArgumentError,
      );
    });
  });
}
