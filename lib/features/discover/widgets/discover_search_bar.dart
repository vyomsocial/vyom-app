import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../screens/discovery_filters_sheet.dart';

/// Universal Search Bar for the Discover Screen
/// Direct search entry point for people, places, events, and interests with filter sheet trigger.
class DiscoverSearchBar extends StatelessWidget {
  final ValueChanged<String>? onSearchChanged;
  final VoidCallback? onFilterTap;
  final TextEditingController? controller;

  const DiscoverSearchBar({
    super.key,
    this.onSearchChanged,
    this.onFilterTap,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = ThemeController.tokens(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      height: 46,
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: tokens.border, width: 1.0),
        boxShadow: tokens.isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0A000000),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(100),
          onTap: () {
            Navigator.pushNamed(context, RouteNames.universalSearch);
          },
          child: Padding(
            padding: const EdgeInsets.only(left: 14, right: 6),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: tokens.primary, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Search people, places, or interests...',
                    style: AppTextStyles.bodyMd(color: tokens.textSecondary)
                        .copyWith(fontSize: 13.5, fontWeight: FontWeight.w400),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                // Filter Settings Trigger
                Tooltip(
                  message: 'Filter Criteria',
                  child: GestureDetector(
                    onTap: () {
                      if (onFilterTap != null) {
                        onFilterTap!();
                      } else {
                        DiscoveryFiltersSheet.show(context);
                      }
                    },
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: tokens.primarySoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.tune_rounded,
                        color: tokens.primary,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
