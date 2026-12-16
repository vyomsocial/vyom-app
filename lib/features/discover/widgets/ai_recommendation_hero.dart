import 'package:flutter/material.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/images/vyom_network_image.dart';

/// Large Promotional AI Recommendation Hero Banner
/// High-depth card featuring gradient backgrounds, portrait compositions, and primary CTAs.
class AiRecommendationHero extends StatefulWidget {
  final VoidCallback? onExploreTap;
  final VoidCallback? onNearbyTap;

  const AiRecommendationHero({super.key, this.onExploreTap, this.onNearbyTap});

  @override
  State<AiRecommendationHero> createState() => _AiRecommendationHeroState();
}

class _AiRecommendationHeroState extends State<AiRecommendationHero> {
  int _activeSlide = 0;

  @override
  Widget build(BuildContext context) {
    final tokens = context.vyomColors;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: tokens.border, width: 0.8),
        boxShadow: tokens.isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0A211A28),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      child: Stack(
        children: [
          // Ambient decorative floating sparkles
          Positioned(
            top: 14,
            right: 18,
            child: Icon(
              Icons.auto_awesome,
              size: 24,
              color: tokens.secondaryAccent.withValues(alpha: 0.28),
            ),
          ),
          Positioned(
            bottom: 24,
            right: 90,
            child: Icon(
              Icons.favorite_rounded,
              size: 16,
              color: tokens.primary.withValues(alpha: 0.12),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: AI Powered Badge & Active Synastry Tag
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.surfaceSecondary,
                        borderRadius: BorderRadius.circular(100),
                        border: Border.all(color: tokens.border, width: 0.8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 13,
                            color: tokens.primary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'AI Powered',
                            style:
                                AppTextStyles.labelCaps(color: tokens.primary)
                                    .copyWith(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.primarySoft,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        'Personalized Recommendation',
                        style: AppTextStyles.labelSm(
                          color: tokens.primary,
                        ).copyWith(fontSize: 9.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Main Heading & Composition
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Discover something\nmeaningful.',
                            style:
                                AppTextStyles.headlineMd(
                                  color: tokens.textPrimary,
                                ).copyWith(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  height: 1.25,
                                  letterSpacing: -0.3,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Curated companions & experiences based on your interests.',
                            style:
                                AppTextStyles.bodyMd(
                                  color: tokens.textSecondary,
                                ).copyWith(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Layered Profile Avatars Composition
                    SizedBox(
                      width: 76,
                      height: 64,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: 0,
                            bottom: 2,
                            child: _buildAvatarCircle(
                              AssetConstants.mayaPortrait,
                              46,
                            ),
                          ),
                          Positioned(
                            right: 0,
                            top: 0,
                            child: _buildAvatarCircle(
                              AssetConstants.elenaPortrait,
                              52,
                              isTop: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // Dual Action Buttons: "AI Picks" (Primary) and "Explore Nearby" (Outlined)
                Row(
                  children: [
                    Expanded(
                      flex: 6,
                      child: GestureDetector(
                        onTap:
                            widget.onExploreTap ??
                            () => Navigator.pushNamed(
                              context,
                              RouteNames.aiRecommended,
                            ),
                        child: Container(
                          height: 42,
                          decoration: BoxDecoration(
                            color: tokens.primary,
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 15,
                                color: tokens.textOnPrimary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'AI Picks',
                                style:
                                    AppTextStyles.labelInteractive(
                                      color: tokens.textOnPrimary,
                                    ).copyWith(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 5,
                      child: GestureDetector(
                        onTap:
                            widget.onNearbyTap ??
                            () => Navigator.pushNamed(
                              context,
                              RouteNames.travelMode,
                            ),
                        child: Container(
                          height: 42,
                          decoration: BoxDecoration(
                            color: tokens.surfaceSecondary,
                            borderRadius: BorderRadius.circular(100),
                            border: Border.all(
                              color: tokens.border,
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.near_me_rounded,
                                size: 15,
                                color: tokens.primary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Explore Nearby',
                                style:
                                    AppTextStyles.labelSm(
                                      color: tokens.textPrimary,
                                    ).copyWith(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Subtle Carousel Indicator Dots
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(3, (index) {
                    final isCurrent = _activeSlide == index;
                    return GestureDetector(
                      onTap: () => setState(() => _activeSlide = index),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: isCurrent ? 18 : 6,
                        height: 5,
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? AppColors.primaryRose
                              : AppColors.luxuryBorder,
                          borderRadius: BorderRadius.circular(100),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarCircle(
    String imageUrl,
    double size, {
    bool isTop = false,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: isTop ? AppColors.champagneGold : Colors.white,
          width: 2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipOval(
        child: VyomNetworkImage(
          imageUrl: imageUrl,
          fit: BoxFit.cover,
          errorWidget: Container(
            color: AppColors.softRose,
            child: const Icon(Icons.person, color: AppColors.primaryRose),
          ),
        ),
      ),
    );
  }
}
