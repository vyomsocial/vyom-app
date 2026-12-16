import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/billing_service.dart';

void main() {
  group('Batch E Billing & Entitlements', () {
    test('BillingService defaults to free inactive entitlement', () {
      final ent = BillingService.instance.entitlement;
      expect(ent.tier, 'free');
      expect(ent.isActive, isFalse);
      expect(BillingService.instance.isPremium, isFalse);
    });

    test('Batch E SQL migration defines user_entitlements and vyom_get_my_entitlement_v1', () {
      final sql = File(
        'supabase/migrations/202612071005_batch_e_billing_entitlements.sql',
      ).readAsStringSync();
      expect(
        sql.contains('CREATE TABLE IF NOT EXISTS public.user_entitlements'),
        isTrue,
      );
      expect(
        sql.contains(
          'CREATE OR REPLACE FUNCTION public.vyom_get_my_entitlement_v1',
        ),
        isTrue,
      );
    });
  });
}
