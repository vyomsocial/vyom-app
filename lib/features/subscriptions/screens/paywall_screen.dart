import 'package:flutter/material.dart';

import '../../../core/services/billing_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';

/// VYOM Elite VIP Paywall & Subscription Screen
/// Direct reproduction of Google Stitch vyom_elite_vip_paywall_subscription_light_mode.
class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  @override
  void initState() {
    super.initState();
    BillingService.instance.refreshEntitlement();
  }

  @override
  Widget build(BuildContext context) {
    final entitlement = BillingService.instance.entitlement;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close, size: 24),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'VYOM Elite',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.roseVelvetGradient,
              ),
              child: const Icon(Icons.diamond, color: Colors.white, size: 28),
            ),
            const SizedBox(height: 12),
            Text(
              'Unlock Velvet Black Tier',
              style: AppTextStyles.headlineMd(color: AppColors.onSurface),
            ),
            const SizedBox(height: 4),
            Text(
              'Gain effortless access to 99+ admirer secrets, priority matching, and the complete AI Dating Wingman suite.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMd(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 20),

            // Benefits List
            _buildBenefit(
              Icons.visibility,
              'Reveal All 99+ Admirers',
              'See who liked your profile instantly without blur',
            ),
            _buildBenefit(
              Icons.auto_awesome,
              'Unlimited AI Wingman Polish',
              'Personalized opening lines and bio magnetization',
            ),
            _buildBenefit(
              Icons.event_seat,
              'VIP Singles Event Invites',
              'Priority guestlist at curated intimate mixers',
            ),
            _buildBenefit(
              Icons.security,
              'Discreet Emergency Exit',
              'Full unthrottled access to simulated safety calls',
            ),
            const SizedBox(height: 20),

            Text(
              entitlement.isActive
                  ? 'Active tier: ${entitlement.tier} (${entitlement.status})'
                  : 'Google Play Billing checkout requires Play Console product IDs & service account configuration. Current tier: ${entitlement.tier}.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 24),

            PrimaryButton(
              label: BillingService.instance.isRefreshing
                  ? 'Checking Entitlement...'
                  : 'Refresh Entitlement Status',
              icon: Icons.diamond_outlined,
              onPressed: () async {
                final updated = await BillingService.instance
                    .refreshEntitlement();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      updated.isActive
                          ? 'Active subscription: ${updated.tier}'
                          : 'No active Play Store entitlement found. Storefront checkout awaits Play Console configuration.',
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefit(IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: AppColors.primaryFixed,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.bodySm(color: AppColors.onSurface)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  subtitle,
                  style: AppTextStyles.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
