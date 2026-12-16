import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Top Navigation & Filter Pills for Community Screen
class CommunityFilterTabs extends StatelessWidget {
  final String activeTab;
  final ValueChanged<String> onTabSelected;

  static const List<Map<String, dynamic>> tabs = [
    {'id': 'for_you', 'label': 'For You', 'icon': Icons.auto_awesome_rounded},
    {'id': 'explore', 'label': 'Explore', 'icon': Icons.explore_rounded},
    {
      'id': 'my_communities',
      'label': 'My Communities',
      'icon': Icons.groups_rounded,
    },
    {'id': 'discussions', 'label': 'Discussions', 'icon': Icons.forum_rounded},
    {'id': 'events', 'label': 'Events', 'icon': Icons.event_available_rounded},
  ];

  const CommunityFilterTabs({
    super.key,
    required this.activeTab,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: tabs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final tab = tabs[index];
          final String id = tab['id'] as String;
          final String label = tab['label'] as String;
          final IconData icon = tab['icon'] as IconData;
          final bool isSelected = activeTab == id;

          return GestureDetector(
            onTap: () => onTabSelected(id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primaryRose : Colors.white,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: isSelected
                      ? AppColors.primaryRose
                      : AppColors.luxuryBorder,
                  width: 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppColors.primaryRose.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : const [
                        BoxShadow(
                          color: Color(0x06000000),
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 15,
                    color: isSelected ? Colors.white : AppColors.secondaryText,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style:
                        AppTextStyles.labelMd(
                          color: isSelected
                              ? Colors.white
                              : AppColors.primaryText,
                        ).copyWith(
                          fontWeight: isSelected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          fontSize: 12.5,
                        ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
