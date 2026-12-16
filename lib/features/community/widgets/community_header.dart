import 'package:flutter/material.dart';

import '../../../core/widgets/images/vyom_network_image.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/brand/vyom_brand_logo.dart';

/// Top App Bar Header for VYOM Community Screen
/// Features the brand identity, Community title, Search trigger, Notifications badge, and Profile avatar.
class CommunityHeader extends StatelessWidget {
  final int unreadNotifications;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onProfileTap;
  final VoidCallback? onSearchTap;

  const CommunityHeader({
    super.key,
    this.unreadNotifications = 0,
    this.onNotificationTap,
    this.onProfileTap,
    this.onSearchTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        border: const Border(
          bottom: BorderSide(color: AppColors.luxuryBorder, width: 0.6),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left: Brand Logo & Title
          Expanded(
            child: Row(
              children: [
                const VyomBrandLogo(size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            'VYOM',
                            style:
                                AppTextStyles.headlineSm(
                                  color: AppColors.primaryRose,
                                ).copyWith(
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.8,
                                  fontSize: 17,
                                ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.softRose,
                              borderRadius: BorderRadius.circular(100),
                              border: Border.all(
                                color: AppColors.primaryRose.withValues(
                                  alpha: 0.3,
                                ),
                                width: 0.5,
                              ),
                            ),
                            child: Text(
                              'COMMUNITY',
                              style:
                                  AppTextStyles.labelCaps(
                                    color: AppColors.primaryRose,
                                  ).copyWith(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Connect · Engage · Belong',
                        style: AppTextStyles.bodySm(
                          color: AppColors.secondaryText,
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

          const SizedBox(width: 8),

          // Right: Search + Notifications + Profile Avatar
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Search Action
              _buildIconButton(
                context: context,
                icon: Icons.search_rounded,
                tooltip: 'Search Circles & Posts',
                onTap:
                    onSearchTap ??
                    () => Navigator.pushNamed(
                      context,
                      RouteNames.universalSearch,
                    ),
              ),
              const SizedBox(width: 6),

              // Notifications with Badge
              _buildIconButton(
                context: context,
                icon: Icons.notifications_none_rounded,
                badgeCount: unreadNotifications,
                tooltip: 'Notifications',
                onTap:
                    onNotificationTap ??
                    () =>
                        Navigator.pushNamed(context, RouteNames.notifications),
              ),
              const SizedBox(width: 8),

              // User Profile Avatar (Must remain in top-right header)
              GestureDetector(
                onTap:
                    onProfileTap ??
                    () => Navigator.pushNamed(context, RouteNames.profile),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [AppColors.primaryRose, AppColors.burgundyAccent],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1F000000),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const Icon(
                        Icons.person_rounded,
                        size: 20,
                        color: Colors.white,
                      ),
                      ClipOval(
                        child: VyomNetworkImage(
                          imageUrl: AssetConstants.userAvatar,
                          fit: BoxFit.cover,
                          errorWidget: const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton({
    required BuildContext context,
    required IconData icon,
    int badgeCount = 0,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.luxurySecondaryBg,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.luxuryBorder, width: 0.8),
              ),
              child: Icon(icon, size: 19, color: AppColors.primaryText),
            ),
            if (badgeCount > 0)
              Positioned(
                top: -1,
                right: -1,
                child: Container(
                  width: 15,
                  height: 15,
                  decoration: BoxDecoration(
                    color: AppColors.primaryRose,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Center(
                    child: Text(
                      badgeCount > 9 ? '9+' : '$badgeCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
