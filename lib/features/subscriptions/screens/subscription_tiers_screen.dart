import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';

/// 3-Tier Membership & Subscription Comparison Screen
/// Feature Module 11: Premium Subscriptions
class SubscriptionTiersScreen extends StatefulWidget {
  const SubscriptionTiersScreen({super.key});

  @override
  State<SubscriptionTiersScreen> createState() =>
      _SubscriptionTiersScreenState();
}

class _SubscriptionTiersScreenState extends State<SubscriptionTiersScreen> {
  int _selectedTierIndex = 2; // Default to Elite Black

  final List<Map<String, dynamic>> _tiers = [
    {
      'name': 'VYOM Free',
      'price': 'Free',
      'subtitle': 'Essential Chemistry',
      'features': [
        '5 daily curated SoulMatches',
        'Standard local discovery deck',
        'Direct text chat with mutual matches',
        '3D selfie biometric verification',
      ],
    },
    {
      'name': 'VYOM Velvet Plus',
      'price': 'Coming soon',
      'subtitle': 'Expanded Resonance',
      'features': [
        'Unlimited daily SoulMatch profiles',
        'See who liked your profile first',
        '2 Secret Crush vault allocations',
        '1 Monthly Profile Boost to top of deck',
        'Discreet Exit rescue call simulator',
      ],
    },
    {
      'name': 'VYOM Elite Black',
      'price': 'Coming soon',
      'subtitle': 'Premium Intentional Dating',
      'features': [
        'Full AI compatibility & matchmaking insights',
        'Unlimited Travel Mode passport browsing',
        'VIP In-Person Singles Mixer RSVPs',
        'Live Date Mode & Stealth Glance pass',
        'Priority 24/7 Human Trust & Safety concierge',
      ],
    },
  ];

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
          'Membership Tiers',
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
              'Select Your Romantic Cadence',
              textAlign: TextAlign.center,
              style: AppTextStyles.headlineSm(color: AppColors.onSurface),
            ),
            const SizedBox(height: 6),
            Text(
              'Paid memberships are a preview only and are not available yet. No payment will be taken.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 20),

            ...List.generate(_tiers.length, (idx) {
              final tier = _tiers[idx];
              final isSelected = _selectedTierIndex == idx;
              final isElite = idx == 2;

              return Padding(
                padding: const EdgeInsets.only(bottom: 14.0),
                child: GestureDetector(
                  onTap: () => setState(() => _selectedTierIndex = idx),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: isElite
                          ? const Color(0xFF171E29)
                          : context.vyomColors.surface,
                      borderRadius: AppDimensions.roundedDefault,
                      border: Border.all(
                        color: isSelected
                            ? (isElite
                                  ? const Color(0xFF79A6DD)
                                  : context.vyomColors.primary)
                            : context.vyomColors.border,
                        width: isSelected ? 2 : 0.8,
                      ),
                      boxShadow: isSelected
                          ? AppDimensions.cardShadow
                          : AppDimensions.softShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tier['name'] as String,
                                  style: AppTextStyles.titleSm(
                                    color: isElite
                                        ? const Color(0xFFF3F6FA)
                                        : context.vyomColors.textPrimary,
                                  ).copyWith(fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  tier['subtitle'] as String,
                                  style: AppTextStyles.labelSm(
                                    color: isElite
                                        ? const Color(0xFF79A6DD)
                                        : context.vyomColors.interactiveAccent,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              tier['price'] as String,
                              style: AppTextStyles.titleSm(
                                color: isElite
                                    ? const Color(0xFFF3F6FA)
                                    : context.vyomColors.textPrimary,
                              ).copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        Divider(
                          height: 20,
                          color: isElite
                              ? const Color(0xFF303C4B)
                              : context.vyomColors.divider,
                        ),
                        ...((tier['features'] as List<String>).map((feat) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6.0),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.check_circle,
                                  size: 16,
                                  color: isElite
                                      ? const Color(0xFF79A6DD)
                                      : context.vyomColors.interactiveAccent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    feat,
                                    style: AppTextStyles.bodySm(
                                      color: isElite
                                          ? const Color(0xFFB2BDCB)
                                          : context.vyomColors.textPrimary,
                                    ).copyWith(fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          );
                        })),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),

            PrimaryButton(
              text: 'Membership plans — Coming Soon',
              icon: Icons.star,
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text(
                      'Google Play billing is not available yet. No subscription was started.',
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
