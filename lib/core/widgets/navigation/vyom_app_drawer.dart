import 'package:flutter/material.dart';

import '../../../features/discover/screens/discovery_filters_sheet.dart';
import '../../routes/route_names.dart';
import '../../services/auth_service.dart';
import '../../services/profile_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/theme_controller.dart';
import '../brand/vyom_brand_logo.dart';
import '../images/vyom_network_image.dart';

/// Reusable Velvet & Rose App Drawer for VYOM with Dark Mode,
/// live user snapshot, quick theme toggle, section grouping, and footer sign-out.
class VyomAppDrawer extends StatelessWidget {
  final VoidCallback? onOpenFilters;

  const VyomAppDrawer({super.key, this.onOpenFilters});

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.isDark(context);
    final bgCol = ThemeController.cardColor(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);
    final borderCol = ThemeController.borderColor(context);

    final cached = ProfileService.instance.cachedProfile;
    final authUser = AuthService.instance.currentUser;
    final cachedName = cached?.userProfile?.displayName?.trim() ?? '';
    final displayName = cachedName.isNotEmpty
        ? cachedName
        : (authUser?.userMetadata?['full_name']?.toString() ?? 'VYOM Member');
    final instaRaw = cached?.userProfile?.instagramId?.trim() ?? '';
    final subtitleText = instaRaw.isNotEmpty
        ? (instaRaw.startsWith('@') ? instaRaw : '@$instaRaw')
        : 'Exclusive Soulful Circle';
    final avatarUrl = (cached?.media.isNotEmpty ?? false)
        ? cached!.media.first.storageReference
        : (authUser?.userMetadata?['avatar_url']?.toString() ?? '');
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'V';

    final primaryItems = [
      (
        icon: Icons.person_outline_rounded,
        title: 'My Profile',
        route: RouteNames.profile,
        badge: null as String?,
      ),
      (
        icon: Icons.auto_awesome_outlined,
        title: 'VYOM AI Assistant',
        route: RouteNames.vyomAi,
        badge: 'AI',
      ),
      (
        icon: Icons.favorite_border_rounded,
        title: 'AI Recommended Matches',
        route: RouteNames.aiRecommended,
        badge: null,
      ),
      (
        icon: Icons.psychology_outlined,
        title: 'SoulMatch & Chemistry',
        route: RouteNames.soulmatchHome,
        badge: null,
      ),
      (
        icon: Icons.movie_creation_outlined,
        title: 'Vibe Reels',
        route: RouteNames.vibe,
        badge: null,
      ),
      (
        icon: Icons.calendar_today_outlined,
        title: 'Date Planner & Places',
        route: RouteNames.datePlanner,
        badge: null,
      ),
      (
        icon: Icons.celebration_outlined,
        title: 'VIP Events & Mixers',
        route: RouteNames.vipEvents,
        badge: null,
      ),
      (
        icon: Icons.lock_outline_rounded,
        title: 'Secret Crush',
        route: RouteNames.secretCrush,
        badge: null,
      ),
      (
        icon: Icons.flight_takeoff_rounded,
        title: 'Travel Mode',
        route: RouteNames.travelMode,
        badge: null,
      ),
      (
        icon: Icons.tune_rounded,
        title: 'Discovery Filters',
        route: '_filters',
        badge: null,
      ),
    ];

    final secondaryItems = [
      (
        icon: Icons.workspace_premium_outlined,
        title: 'VYOM VIP Membership',
        route: RouteNames.subscriptions,
        badge: 'VIP' as String?,
      ),
      (
        icon: Icons.verified_user_outlined,
        title: 'Claim Your Profile',
        route: RouteNames.claimBargProfile,
        badge: null,
      ),
      (
        icon: Icons.block_rounded,
        title: 'Blocked Users',
        route: RouteNames.blockedUsers,
        badge: null,
      ),
      (
        icon: Icons.shield_outlined,
        title: 'Safety & Trust Center',
        route: RouteNames.trustCenter,
        badge: null,
      ),
      (
        icon: Icons.settings_outlined,
        title: 'Settings',
        route: RouteNames.settings,
        badge: null,
      ),
      (
        icon: Icons.support_agent_rounded,
        title: 'Support & HelpDesk',
        route: RouteNames.helpCenter,
        badge: null,
      ),
      (
        icon: Icons.menu_book_outlined,
        title: 'Vyom Codex',
        route: RouteNames.codex,
        badge: null,
      ),
    ];

    return Drawer(
      backgroundColor: bgCol,
      child: SafeArea(
        child: Column(
          children: [
            // 1. Drawer Brand & Live User Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
              decoration: BoxDecoration(
                color: context.vyomColors.surfaceSecondary,
                border: Border(bottom: BorderSide(color: borderCol)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const VyomBrandLogo(size: 30, showWordmark: true),
                      const Spacer(),
                      ValueListenableBuilder<ThemeMode>(
                        valueListenable: ThemeController.instance,
                        builder: (context, mode, _) {
                          final darkActive = isDark;
                          return IconButton(
                            tooltip: darkActive
                                ? 'Switch to Light Mode'
                                : 'Switch to Dark Mode',
                            onPressed: () {
                              ThemeController.instance.setThemeMode(
                                darkActive ? ThemeMode.light : ThemeMode.dark,
                              );
                            },
                            icon: Icon(
                              darkActive
                                  ? Icons.light_mode_rounded
                                  : Icons.dark_mode_outlined,
                              color: accentCol,
                              size: 20,
                            ),
                            style: IconButton.styleFrom(
                              backgroundColor: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.white.withValues(alpha: 0.75),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.pushNamed(context, RouteNames.profile);
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accentCol.withValues(alpha: 0.14),
                            border: Border.all(
                              color: accentCol.withValues(alpha: 0.4),
                              width: 1.5,
                            ),
                          ),
                          child: ClipOval(
                            child: avatarUrl.isNotEmpty
                                ? VyomNetworkImage(
                                    imageUrl: avatarUrl,
                                    width: 42,
                                    height: 42,
                                    fit: BoxFit.cover,
                                  )
                                : Center(
                                    child: Text(
                                      initial,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: accentCol,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: textCol,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                subtitleText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: instaRaw.isNotEmpty
                                      ? accentCol
                                      : subCol,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: subCol,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 2. Grouped Navigation Items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                    child: Text(
                      'DISCOVER & AI',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: subCol,
                      ),
                    ),
                  ),
                  ...primaryItems.map(
                    (it) => ListTile(
                      dense: true,
                      leading: Icon(
                        it.icon,
                        color: isDark ? accentCol : AppColors.primaryRose,
                        size: 21,
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              it.title,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.8,
                                fontWeight: FontWeight.w600,
                                color: textCol,
                              ),
                            ),
                          ),
                          if (it.badge != null) ...[
                            const SizedBox(width: 6),
                            _buildBadge(it.badge!, accentCol),
                          ],
                        ],
                      ),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: subCol.withValues(alpha: 0.7),
                      ),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        final rootContext = navigator.context;
                        navigator.pop();
                        if (it.route == '_filters') {
                          if (onOpenFilters != null) {
                            onOpenFilters!.call();
                          } else {
                            DiscoveryFiltersSheet.show(rootContext);
                          }
                        } else {
                          navigator.pushNamed(it.route);
                        }
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Divider(color: borderCol, height: 1),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                    child: Text(
                      'ACCOUNT & SAFETY',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: subCol,
                      ),
                    ),
                  ),
                  ...secondaryItems.map(
                    (it) => ListTile(
                      dense: true,
                      leading: Icon(it.icon, color: subCol, size: 20),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              it.title,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: textCol.withValues(alpha: 0.9),
                              ),
                            ),
                          ),
                          if (it.badge != null) ...[
                            const SizedBox(width: 6),
                            _buildBadge(
                              it.badge!,
                              ThemeController.warningColor(context),
                            ),
                          ],
                        ],
                      ),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.pushNamed(it.route);
                      },
                    ),
                  ),
                ],
              ),
            ),

            // 3. Pinned Drawer Footer (Version + Quick Sign Out)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: borderCol)),
              ),
              child: Row(
                children: [
                  Text(
                    'VYOM • v1.0.3',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: subCol,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => _confirmSignOut(context),
                    icon: Icon(
                      Icons.logout_rounded,
                      size: 17,
                      color: ThemeController.errorColor(context),
                    ),
                    label: Text(
                      'Sign Out',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: ThemeController.errorColor(context),
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out of VYOM?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Sign Out',
              style: TextStyle(color: ThemeController.errorColor(ctx)),
            ),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    navigator.pop(); // close drawer
    try {
      await AuthService.instance.signOut();
      navigator.pushNamedAndRemoveUntil(
        RouteNames.welcome,
        (_) => false,
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not sign out: $e')),
      );
    }
  }
}
