import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_dimensions.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/theme_controller.dart';

/// Reusable Bottom Navigation Bar exactly adhering to Google Stitch VYOM UI.
/// Features the 5 primary tabs with the signature glowing Rose Velvet AI center trigger.
class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final int unreadChatsCount;

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    this.unreadChatsCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeController.isDark(context);
    final bgCol = ThemeController.cardColor(context).withValues(alpha: 0.94);
    final borderCol = ThemeController.borderColor(context);

    return Container(
      decoration: BoxDecoration(
        color: bgCol,
        border: Border(top: BorderSide(color: borderCol, width: 0.6)),
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 20,
                  offset: Offset(0, -4),
                ),
              ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: AppDimensions.navBarHeight,
          child: Row(
            children: [
              _buildNavItem(
                context: context,
                index: 0,
                label: 'Discover',
                icon: Icons.explore_outlined,
                activeIcon: Icons.explore,
              ),
              _buildNavItem(
                context: context,
                index: 1,
                label: 'Explore',
                icon: Icons.grid_view_outlined,
                activeIcon: Icons.grid_view_rounded,
              ),
              _buildNavItem(
                context: context,
                index: 2,
                label: 'Chats',
                icon: Icons.chat_bubble_outline,
                activeIcon: Icons.chat_bubble,
                badgeCount: unreadChatsCount,
              ),
              _buildNavItem(
                context: context,
                index: 3,
                label: 'Vyom AI',
                icon: Icons.auto_awesome_outlined,
                activeIcon: Icons.auto_awesome,
              ),
              _buildNavItem(
                context: context,
                index: 4,
                label: 'Community',
                icon: Icons.groups_outlined,
                activeIcon: Icons.groups,
              ),
              _buildNavItem(
                context: context,
                index: 5,
                label: 'Vibe',
                icon: Icons.play_circle_outline,
                activeIcon: Icons.play_circle_filled,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required BuildContext context,
    required int index,
    required String label,
    required IconData icon,
    required IconData activeIcon,
    int badgeCount = 0,
  }) {
    final isSelected = currentIndex == index;
    final activeCol = ThemeController.accentColor(context);
    final inactiveCol = ThemeController.subtextColor(context);

    return Expanded(
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTabSelected(index);
        },
        borderRadius: AppDimensions.roundedFull,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  isSelected ? activeIcon : icon,
                  size: 22,
                  color: isSelected ? activeCol : inactiveCol,
                ),
                if (badgeCount > 0)
                  Positioned(
                    right: -7,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 15,
                      ),
                      decoration: BoxDecoration(
                        color: ThemeController.errorColor(context),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Center(
                        child: Text(
                          badgeCount > 99 ? '99+' : '$badgeCount',
                          style: TextStyle(
                            color: ThemeController.onPrimaryColor(context),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  AppTextStyles.labelSm(
                    color: isSelected ? activeCol : inactiveCol,
                  ).copyWith(
                    fontSize: 10,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
