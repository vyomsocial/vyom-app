import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/billing_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../widgets/billing_product_tile.dart';

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(BillingService.instance.initialize());
  }

  @override
  Widget build(BuildContext context) {
    final service = BillingService.instance;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close, size: 24),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'VYOM Premium',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: AnimatedBuilder(
        animation: service,
        builder: (context, _) {
          final entitlement = service.entitlement;
          final expiry = entitlement.expiresAt;
          final expiryLabel = expiry == null
              ? null
              : DateFormat.yMMMd().add_jm().format(expiry.toLocal());

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppDimensions.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.roseVelvetGradient,
                  ),
                  child: const Icon(
                    Icons.diamond,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'VYOM Premium',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.headlineMd(color: AppColors.onSurface),
                ),
                const SizedBox(height: 6),
                Text(
                  'Prices and availability come directly from Google Play. Purchases activate only after server verification.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMd(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                _statusCard(
                  context,
                  entitlement: entitlement,
                  expiryLabel: expiryLabel,
                ),
                BillingProductTile(
                  productId: BillingService.premiumProductId,
                  title: 'VYOM Premium Subscription',
                  description: 'Recurring subscription. Google Play controls billing and renewal.',
                ),
                BillingProductTile(
                  productId: BillingService.profileBoostProductId,
                  title: 'Profile Boost',
                  description: 'One consumable profile boost credit per purchased quantity.',
                ),
                BillingProductTile(
                  productId: BillingService.callCreditsProductId,
                  title: 'Call Credits',
                  description:
                      'One consumable call credit per purchased quantity.',
                ),
                if (service.lastError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    service.lastError!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: service.isRestoring
                      ? null
                      : () => _runAction(
                          context,
                          service.restorePurchases,
                          success: 'Restore request sent to Google Play.',
                        ),
                  icon: service.isRestoring
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.restore),
                  label: Text(
                    service.isRestoring
                        ? 'Restoring...'
                        : 'Restore Google Play purchases',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: service.isRefreshing
                      ? null
                      : () => _runAction(
                          context,
                          service.refreshEntitlement,
                          success: 'Entitlement refreshed from the server.',
                        ),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh verified status'),
                ),
                if (entitlement.productId == BillingService.premiumProductId &&
                    entitlement.expiresAt != null)
                  TextButton.icon(
                    onPressed: _openPlaySubscriptions,
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Manage subscription in Google Play'),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _statusCard(
    BuildContext context, {
    required VyomEntitlement entitlement,
    required String? expiryLabel,
  }) {
    final status = switch (entitlement.status) {
      'active' =>
        entitlement.autoRenewing ? 'Active and set to renew' : 'Active',
      'cancelled' => 'Cancelled; access remains until the expiry date',
      'grace_period' => 'Payment is in Google Play grace period',
      'on_hold' => 'On hold; premium access is unavailable',
      'paused' => 'Paused; premium access is unavailable',
      'expired' => 'Expired',
      'revoked' || 'refunded' => 'Revoked or refunded',
      'pending' => 'Purchase pending',
      _ => 'No active subscription',
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entitlement.isPremium ? 'Premium: $status' : status,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (expiryLabel != null) ...[
              const SizedBox(height: 4),
              Text('Access through: $expiryLabel'),
            ],
            const SizedBox(height: 4),
            Text('Profile boost credits: ${entitlement.profileBoostCredits}'),
            Text('Call credits: ${entitlement.callCredits}'),
          ],
        ),
      ),
    );
  }

  Future<void> _openPlaySubscriptions() async {
    final uri = Uri.https('play.google.com', '/store/account/subscriptions', {
      'package': 'com.connect.vyom',
      'sku': BillingService.premiumProductId,
    });
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open Google Play subscriptions.'),
        ),
      );
    }
  }

  Future<void> _runAction<T>(
    BuildContext context,
    Future<T> Function() action, {
    required String success,
  }) async {
    try {
      await action();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Bad state: ', '')),
        ),
      );
    }
  }
}
