import 'package:flutter/material.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_brand_logo.dart';
import '../../../core/widgets/images/vyom_network_image.dart';

/// Top App Bar Header for VYOM Discover Screen
/// Matches the clean VYOM design: Drawer icon + Logo + VYOM on left;
/// Search + Notifications badge + Profile Avatar on right.
class DiscoverHeader extends StatelessWidget {
  final int unreadNotifications;
  final VoidCallback? onMenuTap;
  final VoidCallback? onSearchTap;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onProfileTap;

  const DiscoverHeader({
    super.key,
    this.unreadNotifications = 0,
    this.onMenuTap,
    this.onSearchTap,
    this.onNotificationTap,
    this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = ThemeController.tokens(context);
    return Container(
      color: tokens.surface,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 5, 14, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Left: Drawer Menu Icon + Brand Logo
              IconButton(
                onPressed:
                    onMenuTap ?? () => Scaffold.maybeOf(context)?.openDrawer(),
                icon: Icon(
                  Icons.menu_rounded,
                  size: 24,
                  color: tokens.textPrimary,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                tooltip: 'Menu',
              ),
              const SizedBox(width: 2),
              const VyomBrandLogo(size: 30, wordmarkOnly: true),

              const Spacer(),

              // Right: Search, Notifications with Badge, Profile Avatar
              IconButton(
                onPressed:
                    onSearchTap ??
                    () => Navigator.pushNamed(
                      context,
                      RouteNames.universalSearch,
                    ),
                icon: Icon(
                  Icons.search_rounded,
                  size: 24,
                  color: tokens.textSecondary,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                tooltip: 'Search',
              ),
              const SizedBox(width: 4),
              _buildNotificationButton(context),
              const SizedBox(width: 8),
              GestureDetector(
                onTap:
                    onProfileTap ??
                    () => Navigator.pushNamed(context, RouteNames.profile),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: tokens.primary.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                  ),
                  child: const ClipOval(
                    child: VyomNetworkImage(
                      imageUrl: AssetConstants.userAvatar,
                      width: 36,
                      height: 36,
                      fit: BoxFit.cover,
                      memCacheWidth: 120,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationButton(BuildContext context) {
    final tokens = ThemeController.tokens(context);
    return InkWell(
      onTap:
          onNotificationTap ??
          () => Navigator.pushNamed(context, RouteNames.notifications),
      borderRadius: BorderRadius.circular(100),
      child: SizedBox(
        width: 38,
        height: 38,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Icon(
              Icons.notifications_none_rounded,
              size: 24,
              color: tokens.textSecondary,
            ),
            if (unreadNotifications > 0)
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4.5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.primary,
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(color: tokens.surface, width: 1.2),
                  ),
                  child: Text(
                    unreadNotifications > 9 ? '9+' : '$unreadNotifications',
                    style: TextStyle(
                      color: tokens.textOnPrimary,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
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
