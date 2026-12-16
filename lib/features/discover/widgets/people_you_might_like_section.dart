import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_model.dart';

/// Horizontal carousel displaying suggested companion profiles
class PeopleYouMightLikeSection extends StatelessWidget {
  final List<ProfileModel> profiles;
  final ValueChanged<ProfileModel>? onProfileTap;
  final ValueChanged<ProfileModel>? onLikeTap;
  final VoidCallback? onSeeAll;

  const PeopleYouMightLikeSection({
    super.key,
    required this.profiles,
    this.onProfileTap,
    this.onLikeTap,
    this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    if (profiles.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'People You Might Like',
                    style: AppTextStyles.titleSm(color: AppColors.primaryText)
                        .copyWith(fontWeight: FontWeight.w700, fontSize: 17),
                  ),
                  Text(
                    'People Who Match Your Interests',
                    style: AppTextStyles.caption(color: AppColors.secondaryText)
                        .copyWith(fontSize: 11),
                  ),
                ],
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap:
                    onSeeAll ??
                    () =>
                        Navigator.pushNamed(context, RouteNames.aiRecommended),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Row(
                    children: [
                      Text(
                        'See All',
                        style: AppTextStyles.labelSm(
                          color: AppColors.primaryRose,
                        ).copyWith(fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                      const SizedBox(width: 3),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 13,
                        color: AppColors.primaryRose,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Carousel of Profile Cards
        SizedBox(
          height: 215,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: profiles.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final p = profiles[index];
              return _buildProfileItem(context, p);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildProfileItem(BuildContext context, ProfileModel p) {
    final comp = (p.compatibilityMatch <= 1.0)
        ? (p.compatibilityMatch * 100).toInt()
        : p.compatibilityMatch.toInt();

    return GestureDetector(
      onTap: () {
        if (onProfileTap != null) {
          onProfileTap!(p);
        } else {
          Navigator.pushNamed(context, RouteNames.profileDetail, arguments: p);
        }
      },
      child: Container(
        width: 140,
        decoration: BoxDecoration(
          color: p.hasGoldBadge
              ? (ThemeController.isDark(context)
                    ? const Color(0xFF211908)
                    : const Color(0xFFFFFCF2))
              : ThemeController.cardColor(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: p.hasGoldBadge
                ? VyomOfficialTheme.goldPrimary
                : ThemeController.borderColor(context),
            width: p.hasGoldBadge ? 1.4 : 0.9,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C000000),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Portrait with Favorite Heart & Compatibility Pill
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  child: SizedBox(
                    width: 140,
                    height: 135,
                    child: VyomNetworkImage(
                      imageUrl: p.imageUrl,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                // Top-Right Favorite Heart Icon
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: () => onLikeTap?.call(p),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.88),
                        shape: BoxShape.circle,
                        boxShadow: const [
                          BoxShadow(color: Color(0x1A000000), blurRadius: 4),
                        ],
                      ),
                      child: const Icon(
                        Icons.favorite_border_rounded,
                        size: 16,
                        color: AppColors.primaryRose,
                      ),
                    ),
                  ),
                ),
                // Bottom-Left Compatibility Match Pill
                Positioned(
                  bottom: 6,
                  left: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.local_fire_department_rounded,
                          size: 11,
                          color: AppColors.primaryRose,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '$comp%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // Name, Age & Tags
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${p.name}, ${p.age}',
                          style: AppTextStyles.labelInteractive(
                            color: ThemeController.textColor(context),
                          ).copyWith(fontSize: 13, fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (p.isVerified || p.hasGoldBadge) ...[
                        const SizedBox(width: 3),
                        VyomVerificationBadge(
                          isVerified: p.isVerified,
                          isOfficial: p.isOfficial,
                          isPremium: p.isPremium,
                          size: 13,
                          standardColor: AppColors.primaryRose,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    p.tags.isNotEmpty ? p.tags.first : p.profession,
                    style: AppTextStyles.caption(
                      color: ThemeController.subtextColor(context),
                    ).copyWith(fontSize: 10.5, fontWeight: FontWeight.w500),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
