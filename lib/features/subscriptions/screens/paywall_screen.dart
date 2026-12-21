import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/billing_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../models/vyom_plus_catalog.dart';
import '../widgets/billing_product_tile.dart';

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key, this.initialTier});

  final VyomPlusTier? initialTier;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  late VyomPlusTier _selectedTier;
  bool _showComparison = false;

  @override
  void initState() {
    super.initState();
    _selectedTier = widget.initialTier ?? VyomPlusTier.pro;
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
          'VYOM Plus',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: () => setState(() => _showComparison = !_showComparison),
            child: Text(_showComparison ? 'Plans' : 'Compare'),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: service,
        builder: (context, _) {
          final entitlement = service.entitlement;
          final purchaseState = service.purchaseStateFor(
            BillingService.premiumProductId,
          );
          final selectedSpec = VyomPlusCatalog.specForTier(_selectedTier);
          final offer = service.offerForBasePlan(
            selectedSpec.basePlanId,
            preferTrial: !entitlement.hasUsedTrial,
          );
          final displayPrice =
              offer?.formattedPrice ?? selectedSpec.fallbackMonthlyPriceLabel;
          final trialAvailable =
              (offer?.hasFreeTrial ?? false) && !entitlement.hasUsedTrial;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppDimensions.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeroHeader(entitlement),
                const SizedBox(height: 16),
                _buildActiveStatusCard(entitlement, purchaseState),
                if (service.lastError != null &&
                    service.lastError!.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildErrorBanner(service),
                ],
                const SizedBox(height: 16),
                if (_showComparison)
                  _buildComparisonMatrix()
                else ...[
                  _buildTierSelector(service, entitlement),
                  const SizedBox(height: 14),
                  _buildSelectedPlanCard(
                    selectedSpec,
                    displayPrice,
                    trialAvailable,
                    entitlement,
                    purchaseState,
                  ),
                ],
                const SizedBox(height: 20),
                if (entitlement.canApplyForVerifiedBadge) ...[
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pushNamed(
                      context,
                      RouteNames.verifiedProfile,
                    ),
                    icon: const Icon(Icons.verified_rounded),
                    label: const Text('Apply for VYOM Verified Badge'),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  'Boosts & Call Credits Add-Ons',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 8),
                const BillingProductTile(
                  productId: BillingService.profileBoostProductId,
                  title: 'Profile Boost Pack',
                  description: 'Instant profile visibility boost credit verified by Google Play.',
                ),
                const BillingProductTile(
                  productId: BillingService.callCreditsProductId,
                  title: 'Call Credits Pack',
                  description: 'Additional voice & video call credits for eligible conversations.',
                ),
                const SizedBox(height: 12),
                _buildFooterActions(service),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeroHeader(VyomEntitlement entitlement) {
    return Column(
      children: [
        Container(
          width: 58,
          height: 58,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.roseVelvetGradient,
          ),
          child: const Icon(
            Icons.workspace_premium,
            color: Colors.white,
            size: 30,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'VYOM Plus',
          textAlign: TextAlign.center,
          style: AppTextStyles.headlineMd(color: AppColors.onSurface),
        ),
        const SizedBox(height: 4),
        Text(
          entitlement.hasUsedTrial
              ? 'Choose Essential, Pro, or Elite. Monthly auto-renewing Google Play subscription.'
              : 'Start with a 7-day free trial on Essential, Pro, or Elite when offered by Google Play.',
          textAlign: TextAlign.center,
          style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        Text(
          'Prices and availability come directly from Google Play. Purchases activate only after server verification.',
          textAlign: TextAlign.center,
          style: AppTextStyles.caption(color: AppColors.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildActiveStatusCard(
    VyomEntitlement entitlement,
    BillingPurchaseState purchaseState,
  ) {
    final expiry = entitlement.expiresAt;
    final expiryLabel = expiry == null
        ? null
        : DateFormat.yMMMd().add_jm().format(expiry.toLocal());
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  entitlement.isActive
                      ? Icons.check_circle
                      : Icons.person_outline,
                  color: entitlement.isActive
                      ? AppColors.success
                      : AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    entitlement.isActive
                        ? '${entitlement.tierDisplayName}${entitlement.isTrial ? ' (7-Day Free Trial)' : ''}'
                        : 'Current Plan: Free',
                    style: AppTextStyles.titleSm(color: AppColors.onSurface),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Boosts: ${entitlement.profileBoostCredits} · Call Credits: ${entitlement.callCredits}'
              '${expiryLabel != null ? ' · ${entitlement.autoRenewing ? 'Renews' : 'Ends'} $expiryLabel' : ''}',
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
            if (purchaseState == BillingPurchaseState.verifying ||
                purchaseState == BillingPurchaseState.launching) ...[
              const SizedBox(height: 8),
              const LinearProgressIndicator(),
            ],
            if (purchaseState == BillingPurchaseState.pending) ...[
              const SizedBox(height: 8),
              Text(
                'Purchase is pending confirmation from Google Play.',
                style: AppTextStyles.bodySm(color: Colors.amber.shade800),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(BillingService service) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              service.lastError!,
              style: AppTextStyles.bodySm(color: AppColors.error),
            ),
          ),
          TextButton(
            onPressed: () => unawaited(service.refreshProducts()),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildTierSelector(
    BillingService service,
    VyomEntitlement entitlement,
  ) {
    return Row(
      children: VyomPlusCatalog.plans.map((plan) {
        final selected = plan.tier == _selectedTier;
        final offer = service.offerForBasePlan(
          plan.basePlanId,
          preferTrial: !entitlement.hasUsedTrial,
        );
        final priceText =
            offer?.formattedPrice ?? plan.fallbackMonthlyPriceLabel;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _selectedTier = plan.tier),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 8,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.primary.withValues(alpha: 0.1)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected ? AppColors.primary : AppColors.outline,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    if (plan.isMostPopular)
                      Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'POPULAR',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    Text(
                      plan.name,
                      style: AppTextStyles.titleSm(color: AppColors.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      priceText,
                      style: AppTextStyles.bodySm(color: AppColors.primary),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSelectedPlanCard(
    VyomPlusPlanSpec spec,
    String displayPrice,
    bool trialAvailable,
    VyomEntitlement entitlement,
    BillingPurchaseState purchaseState,
  ) {
    final isCurrentPlan =
        entitlement.isActive && entitlement.plusTier == spec.tier;
    final busy =
        purchaseState == BillingPurchaseState.launching ||
        purchaseState == BillingPurchaseState.verifying;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'VYOM Plus ${spec.name}',
                  style: AppTextStyles.titleMd(color: AppColors.onSurface),
                ),
                Text(
                  displayPrice,
                  style: AppTextStyles.titleSm(color: AppColors.primary),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              spec.tagline,
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            ...spec.benefits.map(
              (b) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 18,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        b,
                        style: AppTextStyles.bodySm(color: AppColors.onSurface),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: busy
                  ? 'Processing...'
                  : isCurrentPlan
                  ? 'Current Active Plan'
                  : trialAvailable
                  ? 'Start 7-Day Free Trial'
                  : 'Subscribe to ${spec.name}',
              onPressed: (busy || isCurrentPlan)
                  ? null
                  : () => _openTrialOrSubscribeConfirmation(
                      spec,
                      displayPrice,
                      trialAvailable,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComparisonMatrix() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Compare VYOM Plus Tiers',
              style: AppTextStyles.titleSm(color: AppColors.onSurface),
            ),
            const SizedBox(height: 8),
            const _CompareRow('Monthly Price', '₹149', '₹499', '₹799'),
            const _CompareRow('Profile Boosts / mo', '1', '3', '5'),
            const _CompareRow('Call Credits / mo', '30', '150', '300'),
            const _CompareRow(
              'Match & Profile Insights',
              'Basic',
              'Full',
              'Full+',
            ),
            const _CompareRow('Chemistry Radar & Travel', '—', 'Yes', 'Yes'),
            const _CompareRow('Verified Badge Eligibility', '—', 'Yes', 'Yes'),
            const _CompareRow('VIP Events & Wrapped', '—', '—', 'Yes'),
          ],
        ),
      ),
    );
  }

  Widget _buildFooterActions(BillingService service) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: service.isRestoring
              ? null
              : () => _runAction(service.restorePurchases),
          child: Text(
            service.isRestoring ? 'Restoring...' : 'Restore Purchases',
          ),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () async {
            final uri = Uri.parse(
              'https://play.google.com/store/account/subscriptions',
            );
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          },
          child: const Text('Manage Subscription in Google Play'),
        ),
        Text(
          'Subscriptions auto-renew monthly via Google Play unless cancelled before the renewal date.',
          textAlign: TextAlign.center,
          style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
        ),
      ],
    );
  }

  Future<void> _openTrialOrSubscribeConfirmation(
    VyomPlusPlanSpec spec,
    String displayPrice,
    bool trialAvailable,
  ) async {
    final now = DateTime.now();
    final trialEnd = now.add(const Duration(days: 7));
    final fmt = DateFormat.yMMMd();

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                trialAvailable
                    ? 'Confirm 7-Day Free Trial'
                    : 'Confirm VYOM Plus ${spec.name}',
                style: AppTextStyles.titleMd(color: AppColors.onSurface),
              ),
              const SizedBox(height: 10),
              Text(
                trialAvailable
                    ? '• Tier: VYOM Plus ${spec.name}\n'
                          '• Trial Starts: ${fmt.format(now)}\n'
                          '• Trial Ends: ${fmt.format(trialEnd)}\n'
                          '• First Payment Date: ${fmt.format(trialEnd)}\n'
                          '• Renewal Amount: $displayPrice (monthly auto-renewing)\n'
                          '• Cancel anytime in Google Play before ${fmt.format(trialEnd)} to avoid charges.'
                    : '• Tier: VYOM Plus ${spec.name}\n'
                          '• Price: $displayPrice (monthly auto-renewing)\n'
                          '• Billed via Google Play. Cancel anytime in Google Play.',
                style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: trialAvailable
                    ? 'Continue to Google Play'
                    : 'Subscribe Now',
                onPressed: () => Navigator.pop(ctx, true),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Not Now'),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true) {
      await _runAction(
        () => BillingService.instance.purchasePlusPlan(
          basePlanId: spec.basePlanId,
          useFreeTrialIfEligible: trialAvailable,
        ),
      );
    }
  }

  Future<void> _runAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error),
      );
    }
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow(this.label, this.essential, this.pro, this.elite);

  final String label;
  final String essential;
  final String pro;
  final String elite;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: AppTextStyles.bodySm(color: AppColors.onSurface),
            ),
          ),
          Expanded(child: Text(essential, textAlign: TextAlign.center)),
          Expanded(child: Text(pro, textAlign: TextAlign.center)),
          Expanded(child: Text(elite, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}
