import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_text_styles.dart';

/// Reusable Error State View
class ErrorStateView extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback? onRetry;

  const ErrorStateView({
    super.key,
    this.title = 'Unable to Load',
    this.message = 'Something unexpected occurred. Please check your connection and try again.',
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.vyomColors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.margin,
          vertical: 32,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: tokens.error.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(color: tokens.error.withValues(alpha: 0.35)),
              ),
              child: Icon(
                Icons.wifi_off_rounded,
                size: 36,
                color: tokens.error,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.titleSm(color: tokens.textPrimary)
                  .copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(color: tokens.textSecondary),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 22),
              OutlinedButton.icon(
                icon: Icon(
                  Icons.refresh,
                  size: 18,
                  color: tokens.interactiveAccent,
                ),
                label: Text(
                  'Retry Connection',
                  style: AppTextStyles.labelInteractive(
                    color: tokens.interactiveAccent,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: tokens.interactiveAccent),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppDimensions.roundedFull,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
