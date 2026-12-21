import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/billing_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../widgets/billing_product_tile.dart';

class SubscriptionTiersScreen extends StatefulWidget {
  const SubscriptionTiersScreen({super.key});

  @override
  State<SubscriptionTiersScreen> createState() =>
      _SubscriptionTiersScreenState();
}

class _SubscriptionTiersScreenState extends State<SubscriptionTiersScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(BillingService.instance.initialize());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'VYOM Plus & Credits',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Choose a product',
              textAlign: TextAlign.center,
              style: AppTextStyles.headlineSm(color: AppColors.onSurface),
            ),
            const SizedBox(height: 6),
            Text(
              'Localized prices and availability are loaded from Google Play. No access is granted until the server verifies the purchase.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            const BillingProductTile(
              productId: BillingService.premiumProductId,
              title: 'VYOM Plus Membership (Essential, Pro, Elite)',
              description:
                  'Monthly auto-renewing Google Play subscription with 7-day trial for eligible new subscribers.',
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton(
                onPressed: () =>
                    Navigator.pushNamed(context, RouteNames.subscriptions),
                child: const Text('Compare Essential / Pro / Elite Plans'),
              ),
            ),
            const BillingProductTile(
              productId: BillingService.profileBoostProductId,
              title: 'Profile Boost',
              description: 'One verified profile boost credit per quantity.',
            ),
            const BillingProductTile(
              productId: BillingService.callCreditsProductId,
              title: 'Call Credits',
              description: 'One verified call credit per quantity.',
            ),
            AnimatedBuilder(
              animation: BillingService.instance,
              builder: (context, _) {
                final service = BillingService.instance;
                final entitlement = service.entitlement;
                return Card(
                  child: ListTile(
                    title: Text(
                      entitlement.isPremium
                          ? 'Premium ${entitlement.status}'
                          : 'Free account',
                    ),
                    subtitle: Text(
                      'Profile boosts: ${entitlement.profileBoostCredits}  •  '
                      'Call credits: ${entitlement.callCredits}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Refresh verified status',
                      onPressed: service.isRefreshing
                          ? null
                          : () async {
                              try {
                                await service.refreshEntitlement();
                              } catch (error) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(error.toString())),
                                );
                              }
                            },
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                try {
                  await BillingService.instance.restorePurchases();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Restore request sent to Google Play.'),
                    ),
                  );
                } catch (error) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(error.toString())));
                }
              },
              icon: const Icon(Icons.restore),
              label: const Text('Restore purchases'),
            ),
          ],
        ),
      ),
    );
  }
}
