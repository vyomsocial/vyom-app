import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/community_model.dart';

/// Horizontal carousel displaying curated social circles and communities
class TrendingCommunitiesSection extends StatelessWidget {
  final List<CommunityCircleModel>? circles;
  final ValueChanged<CommunityCircleModel>? onCircleTap;
  final VoidCallback? onSeeAll;

  const TrendingCommunitiesSection({
    super.key,
    this.circles,
    this.onCircleTap,
    this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    final list = circles ?? const <CommunityCircleModel>[];
    if (list.isEmpty) return const SizedBox.shrink();
    final textCol = ThemeController.textColor(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Trending Communities',
                style: AppTextStyles.titleSm(color: textCol)
                    .copyWith(fontWeight: FontWeight.w700, fontSize: 17),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap:
                    onSeeAll ??
                    () => Navigator.pushNamed(context, RouteNames.community),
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

        // Communities Horizontal Cards
        SizedBox(
          height: 190,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: list.length,
            separatorBuilder: (context, index) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              final c = list[index];
              return _buildCommunityCard(context, c);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCommunityCard(BuildContext context, CommunityCircleModel c) {
    return GestureDetector(
      onTap: () {
        if (onCircleTap != null) {
          onCircleTap!(c);
        } else {
          Navigator.pushNamed(context, RouteNames.community);
        }
      },
      child: Container(
        width: 240,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.luxuryBorder, width: 0.9),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cover Image + Badge
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  child: SizedBox(
                    width: 240,
                    height: 95,
                    child: VyomNetworkImage(
                      imageUrl: c.imageUrl,
                      fit: BoxFit.cover,
                      errorWidget: Container(
                        color: AppColors.softRose,
                        child: const Icon(
                          Icons.groups,
                          color: AppColors.mutedText,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      c.badge,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Info & Join Action
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          c.name,
                          style: AppTextStyles.titleSm(
                            color: AppColors.primaryText,
                          ).copyWith(fontSize: 13, fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        c.memberCount,
                        style: AppTextStyles.caption(
                          color: AppColors.secondaryText,
                        ).copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    c.description,
                    style: AppTextStyles.bodySm(color: AppColors.secondaryText)
                        .copyWith(fontSize: 10.5),
                    maxLines: 2,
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
