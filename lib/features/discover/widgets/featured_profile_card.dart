import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../models/profile_model.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../core/widgets/indicators/compatibility_score_ring.dart';

/// Featured Discovery Profile Card
/// Horizontal discovery card featuring high-resolution portrait on the left,
/// rich metadata on the right, circular compatibility ring, and quick action buttons.
class FeaturedProfileCard extends StatelessWidget {
  final ProfileModel profile;
  final VoidCallback onPass;
  final VoidCallback onLike;
  final VoidCallback onSuperLike;
  final VoidCallback? onMoreOptions;

  const FeaturedProfileCard({
    super.key,
    required this.profile,
    required this.onPass,
    required this.onLike,
    required this.onSuperLike,
    this.onMoreOptions,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.isDark(context);
    final isGold = profile.hasGoldBadge;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: isGold
            ? (isDark ? const Color(0xFF211908) : const Color(0xFFFFFCF2))
            : ThemeController.cardColor(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isGold
              ? VyomOfficialTheme.goldPrimary
              : ThemeController.borderColor(context),
          width: isGold ? 1.6 : 0.8,
        ),
        boxShadow: isGold
            ? [
                BoxShadow(
                  color: VyomOfficialTheme.goldPrimary.withValues(alpha: 0.25),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ]
            : isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0D211A28),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            Navigator.pushNamed(
              context,
              RouteNames.profileDetail,
              arguments: profile,
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Content: Left Image + Right Metadata & Compatibility
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // LEFT: Large Portrait Image with Online Indicator
                    _buildPortrait(context),

                    const SizedBox(width: 14),

                    // RIGHT: Profile Details & Compatibility
                    Expanded(child: _buildDetailsColumn(context)),
                  ],
                ),

                const SizedBox(height: 14),

                // Why You Match Card
                if (profile.whyYouMatch.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: context.vyomColors.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: context.vyomColors.borderSubtle,
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          size: 14,
                          color: context.vyomColors.primary,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'WHY YOU MATCH',
                                style:
                                    AppTextStyles.labelCaps(
                                      color: context.vyomColors.primary,
                                    ).copyWith(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                profile.whyYouMatch,
                                style:
                                    AppTextStyles.bodySm(
                                      color: context.vyomColors.textPrimary,
                                    ).copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w400,
                                    ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Action Ribbon (Pass, Super Like, Like, More Options)
                _buildActionButtons(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPortrait(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 130,
          height: 175,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              fit: StackFit.expand,
              children: [
                VyomNetworkImage(
                  imageUrl: profile.imageUrl,
                  fit: BoxFit.cover,
                  memCacheWidth: 500,
                  errorWidget: Container(
                    color: AppColors.luxurySecondaryBg,
                    child: const Icon(
                      Icons.person,
                      size: 50,
                      color: AppColors.mutedText,
                    ),
                  ),
                ),
                // Gradient scrim at base of photo
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.transparent, Color(0x991E1B1D)],
                      stops: [0.6, 1.0],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
                // Distance badge at bottom of photo
                Positioned(
                  bottom: 6,
                  left: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.place_rounded,
                          size: 10,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '${profile.distanceMiles.toStringAsFixed(1)} mi',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Online Status Dot Indicator
        Positioned(
          top: 8,
          right: 8,
          child: Container(
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              color: AppColors.successGreen,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailsColumn(BuildContext context) {
    final compPercent = (profile.compatibilityMatch <= 1.0)
        ? (profile.compatibilityMatch * 100).toInt()
        : profile.compatibilityMatch.toInt();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Name & Verification Badge
        Row(
          children: [
            Flexible(
              child: Text(
                profile.name,
                style: AppTextStyles.headlineSm(
                  color: ThemeController.textColor(context),
                ).copyWith(fontWeight: FontWeight.w800, fontSize: 18),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            VyomVerificationBadge(
              isVerified: profile.isVerified,
              isOfficial: profile.isOfficial,
              isPremium: profile.isPremium,
              size: 16,
              showOfficialLabel: profile.hasGoldBadge,
              standardColor: AppColors.primaryRose,
            ),
          ],
        ),

        const SizedBox(height: 2),

        // Age & Location
        Text(
          '${profile.age} years • ${profile.location}',
          style: AppTextStyles.bodySm(
            color: ThemeController.subtextColor(context),
          ).copyWith(fontWeight: FontWeight.w500, fontSize: 12),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),

        const SizedBox(height: 1),

        // Profession
        Text(
          profile.profession,
          style: AppTextStyles.labelSm(color: AppColors.champagneGold)
              .copyWith(fontWeight: FontWeight.w600, fontSize: 11),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),

        const SizedBox(height: 10),

        // Interest Tags (Pills)
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: profile.tags.take(3).map((tag) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: ThemeController.surfaceLow(context),
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: ThemeController.borderColor(context),
                  width: 0.6,
                ),
              ),
              child: Text(
                tag,
                style: AppTextStyles.labelSm(
                  color: ThemeController.textColor(context),
                ).copyWith(fontSize: 10, fontWeight: FontWeight.w500),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 10),

        // Compatibility Meter & Score Pill
        Row(
          children: [
            CompatibilityScoreRing(
              score: compPercent.toDouble(),
              size: 42,
              strokeWidth: 4,
              showPercentage: true,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    compPercent >= 90
                        ? 'Great match!'
                        : (compPercent >= 75
                              ? 'Strong affinity'
                              : 'Good chemistry'),
                    style: AppTextStyles.labelSm(color: AppColors.primaryRose)
                        .copyWith(fontWeight: FontWeight.w800, fontSize: 11.5),
                  ),
                  Text(
                    '$compPercent% Compatibility Match',
                    style: AppTextStyles.caption(
                      color: ThemeController.subtextColor(context),
                    ).copyWith(fontSize: 10),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        // Pass Button
        Tooltip(
          message: 'Pass',
          child: _actionButton(
            icon: Icons.close_rounded,
            iconColor: ThemeController.subtextColor(context),
            bgColor: ThemeController.surfaceLow(context),
            borderColor: ThemeController.borderColor(context),
            size: 44,
            iconSize: 22,
            onTap: onPass,
          ),
        ),

        // Super Like Button
        Tooltip(
          message: 'Super Like',
          child: _actionButton(
            icon: Icons.star_rounded,
            iconColor: context.vyomColors.warning,
            bgColor: context.vyomColors.warning.withValues(alpha: 0.12),
            borderColor: context.vyomColors.warning.withValues(alpha: 0.35),
            size: 44,
            iconSize: 22,
            onTap: onSuperLike,
          ),
        ),

        // Like / Spark Button (Primary Accent)
        Tooltip(
          message: 'Like',
          child: GestureDetector(
            onTap: onLike,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.vyomColors.primary,
                boxShadow: context.isDarkMode
                    ? null
                    : const [
                        BoxShadow(
                          color: Color(0x1F326DBB),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
              ),
              child: Icon(
                Icons.favorite_rounded,
                color: context.vyomColors.textOnPrimary,
                size: 26,
              ),
            ),
          ),
        ),

        // More Options Menu Button
        Tooltip(
          message: 'More Options',
          child: _actionButton(
            icon: Icons.more_horiz_rounded,
            iconColor: ThemeController.textColor(context),
            bgColor: ThemeController.surfaceLow(context),
            borderColor: ThemeController.borderColor(context),
            size: 44,
            iconSize: 20,
            onTap: onMoreOptions ?? () => _showMoreSheet(context),
          ),
        ),
      ],
    );
  }

  Widget _actionButton({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required Color borderColor,
    required double size,
    required double iconSize,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bgColor,
          shape: BoxShape.circle,
          border: Border.all(color: borderColor, width: 1),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Icon(icon, color: iconColor, size: iconSize),
      ),
    );
  }

  void _showMoreSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.luxuryBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                profile.name,
                style: AppTextStyles.headlineSm(
                  color: ThemeController.textColor(context),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(
                  Icons.share_outlined,
                  color: ThemeController.iconColor(context),
                ),
                title: const Text('Share Profile'),
                onTap: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Sharing ${profile.name}\'s profile link'),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.flag_outlined,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Report Profile',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.pushNamed(
                    context,
                    RouteNames.reportUser,
                    arguments: {
                      'reportedUserId': profile.id,
                      'reportedUserName': profile.name,
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
