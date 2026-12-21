import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/routes/route_names.dart';
import 'package:vyom/core/services/billing_service.dart';
import 'package:vyom/features/subscriptions/models/vyom_plus_catalog.dart';
import 'package:vyom/features/subscriptions/screens/paywall_screen.dart';

void main() {
  group('VyomEntitlement & VYOM Plus tier mapping', () {
    test(
      'free and essential cannot apply for Verified Badge; pro and elite can',
      () {
        final free = VyomEntitlement.free();
        expect(free.plusTier, VyomPlusTier.free);
        expect(free.canApplyForVerifiedBadge, isFalse);

        final essential = VyomEntitlement.fromRow({
          'tier': 'essential',
          'status': 'active',
          'is_active': true,
          'base_plan_id': 'essential-149',
          'profile_boost_credits': 1,
          'call_credits': 30,
        });
        expect(essential.isEssential, isTrue);
        expect(essential.canApplyForVerifiedBadge, isFalse);

        final pro = VyomEntitlement.fromRow({
          'tier': 'pro',
          'status': 'active',
          'is_active': true,
          'base_plan_id': 'pro-499',
          'is_trial': true,
          'has_used_trial': true,
          'profile_boost_credits': 3,
          'call_credits': 150,
        });
        expect(pro.isPro, isTrue);
        expect(pro.isTrial, isTrue);
        expect(pro.hasUsedTrial, isTrue);
        expect(pro.canApplyForVerifiedBadge, isTrue);

        final elite = VyomEntitlement.fromRow({
          'tier': 'elite',
          'status': 'active',
          'is_active': true,
          'base_plan_id': 'elite-799',
          'profile_boost_credits': 5,
          'call_credits': 300,
        });
        expect(elite.isElite, isTrue);
        expect(elite.canApplyForVerifiedBadge, isTrue);
      },
    );

    test('expired subscription fails closed to free', () {
      final expired = VyomEntitlement.fromRow({
        'tier': 'pro',
        'status': 'active',
        'is_active': true,
        'expires_at': '2020-01-01T00:00:00Z',
      });
      expect(expired.isActive, isFalse);
      expect(expired.plusTier, VyomPlusTier.free);
      expect(expired.canApplyForVerifiedBadge, isFalse);
    });

    test('Discover gating enforces tier hierarchy', () {
      final essential = VyomEntitlement.fromRow({
        'tier': 'essential',
        'status': 'active',
        'is_active': true,
      });
      final pro = VyomEntitlement.fromRow({
        'tier': 'pro',
        'status': 'active',
        'is_active': true,
      });

      expect(
        VyomPlusCatalog.requiredTierForDiscoverRoute(
          RouteNames.profileInsights,
        ),
        VyomPlusTier.essential,
      );
      expect(
        VyomPlusCatalog.requiredTierForDiscoverRoute(RouteNames.chemistryRadar),
        VyomPlusTier.pro,
      );
      expect(
        VyomPlusCatalog.requiredTierForDiscoverRoute(RouteNames.vipEvents),
        VyomPlusTier.elite,
      );
      expect(
        VyomPlusCatalog.entitlementMeetsRequirement(
          essential,
          VyomPlusTier.essential,
        ),
        isTrue,
      );
      expect(
        VyomPlusCatalog.entitlementMeetsRequirement(
          essential,
          VyomPlusTier.pro,
        ),
        isFalse,
      );
      expect(
        VyomPlusCatalog.entitlementMeetsRequirement(pro, VyomPlusTier.pro),
        isTrue,
      );
      expect(
        VyomPlusCatalog.entitlementMeetsRequirement(pro, VyomPlusTier.elite),
        isFalse,
      );
    });

    test(
      'VYOM Plus catalog matches required base plans and monthly quotas',
      () {
        expect(VyomPlusCatalog.plans.length, 3);
        expect(VyomPlusCatalog.plans[0].basePlanId, 'essential-149');
        expect(VyomPlusCatalog.plans[0].monthlyBoosts, 1);
        expect(VyomPlusCatalog.plans[0].monthlyCallCredits, 30);
        expect(VyomPlusCatalog.plans[1].basePlanId, 'pro-499');
        expect(VyomPlusCatalog.plans[1].monthlyBoosts, 3);
        expect(VyomPlusCatalog.plans[1].monthlyCallCredits, 150);
        expect(VyomPlusCatalog.plans[2].basePlanId, 'elite-799');
        expect(VyomPlusCatalog.plans[2].monthlyBoosts, 5);
        expect(VyomPlusCatalog.plans[2].monthlyCallCredits, 300);
      },
    );
  });

  testWidgets('PaywallScreen displays VYOM Plus tiers and comparison toggle', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PaywallScreen()));
    await tester.pump();

    expect(find.text('VYOM Plus'), findsWidgets);
    expect(find.text('Essential'), findsOneWidget);
    expect(find.text('Pro'), findsOneWidget);
    expect(find.text('Elite'), findsOneWidget);

    await tester.tap(find.text('Compare'));
    await tester.pump();
    expect(find.text('Compare VYOM Plus Tiers'), findsOneWidget);
  });
}
