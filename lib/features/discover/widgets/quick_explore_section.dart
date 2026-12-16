import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

class QuickExploreItem {
  final String label;
  final IconData icon;
  final String route;
  final int bgHex;
  final int iconHex;

  const QuickExploreItem({
    required this.label,
    required this.icon,
    required this.route,
    required this.bgHex,
    required this.iconHex,
  });
}

/// Quick Explore 6-category horizontal tile grid
class QuickExploreSection extends StatelessWidget {
  final ValueChanged<String>? onCategorySelected;
  final VoidCallback? onSeeAll;

  const QuickExploreSection({
    super.key,
    this.onCategorySelected,
    this.onSeeAll,
  });

  static const List<QuickExploreItem> items = [
    QuickExploreItem(
      label: 'People',
      icon: Icons.people_alt_rounded,
      route: RouteNames.discover,
      bgHex: 0xFFFCE8ED,
      iconHex: 0xFFE94468,
    ),
    QuickExploreItem(
      label: 'Places',
      icon: Icons.place_rounded,
      route: RouteNames.travelMode,
      bgHex: 0xFFEEEBFF,
      iconHex: 0xFF7C5CBF,
    ),
    QuickExploreItem(
      label: 'Events',
      icon: Icons.event_available_rounded,
      route: RouteNames.vipEvents,
      bgHex: 0xFFE8F4FD,
      iconHex: 0xFF2186C4,
    ),
    QuickExploreItem(
      label: 'Communities',
      icon: Icons.groups_rounded,
      route: RouteNames.community,
      bgHex: 0xFFE8FAF0,
      iconHex: 0xFF299B72,
    ),
    QuickExploreItem(
      label: 'Creators',
      icon: Icons.auto_awesome_rounded,
      route: RouteNames.vibe,
      bgHex: 0xFFFFF6E0,
      iconHex: 0xFFB89558,
    ),
    QuickExploreItem(
      label: 'Activities',
      icon: Icons.local_activity_rounded,
      route: RouteNames.experiencesHub,
      bgHex: 0xFFFFECF0,
      iconHex: 0xFFD4406A,
    ),
  ];

  @override
  Widget build(BuildContext context) {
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
                'Quick Explore',
                style: AppTextStyles.titleSm(color: AppColors.primaryText)
                    .copyWith(fontWeight: FontWeight.w700, fontSize: 17),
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

        // Horizontal Category Cards
        SizedBox(
          height: 90,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (context, index) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final item = items[index];
              return _buildTile(context, item);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTile(BuildContext context, QuickExploreItem item) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          if (onCategorySelected != null) {
            onCategorySelected!(item.label);
          }
          if (item.label != 'People') {
            Navigator.pushNamed(context, item.route);
          }
        },
        child: Container(
          width: 74,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: Color(item.bgHex),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Color(item.iconHex).withValues(alpha: 0.18),
              width: 0.9,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.8),
                  shape: BoxShape.circle,
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x08000000),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(item.icon, size: 20, color: Color(item.iconHex)),
              ),
              const SizedBox(height: 7),
              Text(
                item.label,
                style: AppTextStyles.labelSm(color: AppColors.primaryText)
                    .copyWith(fontWeight: FontWeight.w600, fontSize: 11),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
