import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/theme_controller.dart';
import '../brand/vyom_brand_logo.dart';

/// Top App Bar matching the Google Stitch header design.
class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final VoidCallback? onFilterTap;
  final VoidCallback? onAvatarTap;
  final bool showBack;
  final bool isTransparent;
  final bool showAvatar;
  final Widget? bottom;
  final double bottomHeight;
  final Widget? trailingTitleContent;

  const CustomAppBar({
    super.key,
    required this.title,
    this.onFilterTap,
    this.onAvatarTap,
    this.showBack = false,
    this.isTransparent = false,
    this.showAvatar = true,
    this.bottom,
    this.bottomHeight = 0,
    this.trailingTitleContent,
  });

  @override
  Size get preferredSize =>
      Size.fromHeight(AppDimensions.appBarHeight + bottomHeight + 2);

  @override
  Widget build(BuildContext context) {
    final bgCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final textCol = ThemeController.textColor(context);
    final accentCol = ThemeController.accentColor(context);
    final surfaceLowCol = ThemeController.surfaceLow(context);

    return Container(
      decoration: BoxDecoration(
        color: isTransparent
            ? Colors.transparent
            : bgCol.withValues(alpha: 0.92),
        border: isTransparent
            ? null
            : Border(bottom: BorderSide(color: borderCol, width: 0.6)),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  12,
                  0,
                  AppDimensions.gutter,
                  0,
                ),
                child: SizedBox(
                  height: AppDimensions.appBarHeight,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          if (showBack) ...[
                            IconButton(
                              icon: const Icon(
                                Icons.arrow_back_ios_new,
                                size: 20,
                              ),
                              color: textCol,
                              onPressed: () => Navigator.maybePop(context),
                            ),
                            const SizedBox(width: 4),
                          ],
                          const VyomBrandLogo(size: 28),
                          if (title.isNotEmpty) ...[
                            const SizedBox(width: 10),
                            Text(
                              title,
                              style:
                                  AppTextStyles.headlineSm(
                                    color: isTransparent
                                        ? Colors.white
                                        : accentCol,
                                  ).copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                            ),
                          ],
                        ],
                      ),
                      if (trailingTitleContent != null)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: trailingTitleContent!,
                          ),
                        ),
                      Row(
                        children: [
                          InkWell(
                            onTap: onFilterTap,
                            borderRadius: AppDimensions.roundedFull,
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: isTransparent
                                    ? Colors.black.withValues(alpha: 0.28)
                                    : surfaceLowCol,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isTransparent
                                      ? Colors.white.withValues(alpha: 0.25)
                                      : borderCol,
                                  width: 0.8,
                                ),
                              ),
                              child: Icon(
                                Icons.tune,
                                size: 19,
                                color: isTransparent ? Colors.white : textCol,
                              ),
                            ),
                          ),
                          if (showAvatar) ...[
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: onAvatarTap,
                              borderRadius: AppDimensions.roundedFull,
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: context.vyomColors.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.person,
                                  size: 18,
                                  color: context.vyomColors.textOnPrimary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (bottom != null) SizedBox(height: bottomHeight, child: bottom),
          ],
        ),
      ),
    );
  }
}
