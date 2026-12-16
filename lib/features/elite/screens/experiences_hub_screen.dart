import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/billing_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/cards/vyom_card.dart';

/// Next-Generation Feature Discovery Ecosystem Hub
/// Part 9: VYOM Premium Experience Discovery
class ExperiencesHubScreen extends StatelessWidget {
  const ExperiencesHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final isDark = ThemeController.isDark(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'VYOM Ecosystem Hub',
          style: AppTextStyles.titleSm(color: textCol),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        children: [
          // Ecosystem Header
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF241B2F), cardCol]
                    : [const Color(0xFFFFF0F4), Colors.white],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: AppDimensions.roundedDefault,
              border: Border.all(color: AppColors.primary, width: 1.2),
              boxShadow: isDark ? null : AppDimensions.softShadow,
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.auto_awesome,
                      color: AppColors.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'MODERN MEANINGFUL ROMANCE',
                      style: AppTextStyles.labelCaps(color: AppColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'The 5 Branded Experience Ecosystems',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.headlineSm(color: textCol)
                      .copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Explore AI matchmaking, curated live connection lounges, private safety companions, and personalized date plans.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySm(
                    color: subCol,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 1. VYOM Intelligence
          _buildEcosystemSection(
            context: context,
            title: '1. VYOM INTELLIGENCE',
            badge: 'NEURAL COMPATIBILITY',
            tiles: [
              _FeatureTile(
                icon: Icons.radar,
                title: '5-Axis Chemistry Radar',
                desc: 'Multi-dimensional synastry polygon breakdown',
                route: RouteNames.chemistryRadar,
              ),
              _FeatureTile(
                icon: Icons.psychology,
                title: 'Dynamic Personality Archetypes',
                desc: 'Relational attachment & chemistry spectrum',
                route: RouteNames.personalityResults,
              ),
              _FeatureTile(
                icon: Icons.hourglass_top,
                title: 'Slow Dating Mode',
                desc: '1 intentional match per 24 hours with reflection',
                route: RouteNames.slowDating,
              ),
              _FeatureTile(
                icon: Icons.tune,
                title: 'SoulMatch Neural Weights',
                desc: 'Fine-tune matchmaking factor priorities',
                route: RouteNames.soulmatchPreferences,
              ),
            ],
          ),
          const SizedBox(height: 24),

          // 2. VYOM Connections
          _buildEcosystemSection(
            context: context,
            title: '2. VYOM CONNECTIONS',
            badge: 'CURATED ENCOUNTERS',
            tiles: [
              _FeatureTile(
                icon: Icons.flash_on,
                title: 'Speed Dating Lounges',
                desc: 'Scheduled 3-minute video rotation mixers',
                route: RouteNames.speedDating,
              ),
              _FeatureTile(
                icon: Icons.masks,
                title: 'Mystery Match Night',
                desc: 'Portraits concealed until mutual resonance',
                route: RouteNames.mysteryMatch,
              ),
              _FeatureTile(
                icon: Icons.group_add_outlined,
                title: 'Double Date Pairing',
                desc: 'Discover with a trusted wingman ally',
                route: RouteNames.doubleDate,
              ),
              _FeatureTile(
                icon: Icons.auto_stories,
                title: 'Profile Storytelling',
                desc: 'Fullscreen voice & candid visual narratives',
                route: RouteNames.profileStories,
              ),
            ],
          ),
          const SizedBox(height: 24),

          // 3. VYOM Experiences
          _buildEcosystemSection(
            context: context,
            title: '3. VYOM EXPERIENCES',
            badge: 'LIFESTYLE & REFLECTION',
            tiles: [
              _FeatureTile(
                icon: Icons.book_outlined,
                title: 'Date Memory Journal',
                desc: 'Private encrypted reflections & timeline',
                route: RouteNames.dateJournal,
              ),
              _FeatureTile(
                icon: Icons.flight_takeoff,
                title: 'Shared Travel Horizons',
                desc: 'Travel wishlists & shared trip ideas',
                route: RouteNames.travelWishlist,
              ),
              _FeatureTile(
                icon: Icons.favorite_border,
                title: 'Love Languages Explorer',
                desc: 'Care expressions & partner synergy breakdown',
                route: RouteNames.loveLanguages,
              ),
              _FeatureTile(
                icon: Icons.room_service_outlined,
                title: 'Bespoke Date Concierge',
                desc: 'Curated itineraries & priority bookings',
                route: RouteNames.concierge,
              ),
            ],
          ),
          const SizedBox(height: 24),

          // 4. VYOM Trust
          _buildEcosystemSection(
            context: context,
            title: '4. VYOM TRUST',
            badge: 'AUTHENTICITY & SAFETY',
            tiles: [
              _FeatureTile(
                icon: Icons.verified_user,
                title: '3D Video Liveness Scan',
                desc: 'Biometric facial gesture verification studio',
                route: RouteNames.videoVerification,
              ),
              _FeatureTile(
                icon: Icons.shield,
                title: 'SafeDate Safety Companion',
                desc: 'Hourly wellbeing check-ins & ally alerts',
                route: RouteNames.safetyCompanion,
              ),
              _FeatureTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Zero-Exposure Telemetry',
                desc: 'Private location & data controls',
                route: RouteNames.privacyCenter,
              ),
              _FeatureTile(
                icon: Icons.phone_in_talk,
                title: 'Discreet Exit Rescue Simulator',
                desc: 'Scheduled realistic audio escape calls',
                route: RouteNames.discreetExit,
              ),
            ],
          ),
          const SizedBox(height: 24),

          // 5. VYOM Elite
          _buildEcosystemSection(
            context: context,
            title: '5. VYOM ELITE',
            badge: 'PREMIUM MEMBERSHIP',
            tiles: [
              if (BillingService.isBillingEnabled)
                _FeatureTile(
                  icon: Icons.diamond_outlined,
                  title: 'Membership Tiers (Free / Plus / Elite)',
                  desc: 'Full tier comparison matrix & benefits',
                  route: RouteNames.subscriptionTiers,
                ),
              _FeatureTile(
                icon: Icons.nightlife,
                title: 'Live Date Mode Companion',
                desc: 'Stealth glance overlay & conversation cues',
                route: RouteNames.liveDateMode,
              ),
              _FeatureTile(
                icon: Icons.event_available,
                title: 'VIP Singles In-Person Mixers',
                desc: 'Private gallery previews & cocktails RSVPs',
                route: RouteNames.vipEvents,
              ),
            ],
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildEcosystemSection({
    required BuildContext context,
    required String title,
    required String badge,
    required List<_FeatureTile> tiles,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: AppTextStyles.titleSm(
                color: ThemeController.textColor(context),
              ).copyWith(fontWeight: FontWeight.w800),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primaryFixed,
                borderRadius: AppDimensions.roundedFull,
              ),
              child: Text(
                badge,
                style: AppTextStyles.labelCaps(color: AppColors.primary)
                    .copyWith(fontSize: 9),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        VyomCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: List.generate(tiles.length, (idx) {
              final t = tiles[idx];
              return Column(
                children: [
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerHigh,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(t.icon, color: AppColors.primary, size: 20),
                    ),
                    title: Text(
                      t.title,
                      style: AppTextStyles.bodySm(color: AppColors.onSurface)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      t.desc,
                      style: AppTextStyles.labelSm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: AppColors.outline,
                    ),
                    onTap: () => Navigator.pushNamed(context, t.route),
                  ),
                  if (idx < tiles.length - 1) const Divider(height: 1),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _FeatureTile {
  final IconData icon;
  final String title;
  final String desc;
  final String route;

  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.desc,
    required this.route,
  });
}
