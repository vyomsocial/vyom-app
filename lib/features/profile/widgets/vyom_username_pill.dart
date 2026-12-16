import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Shared tap-to-copy `@username` badge used identically on own profile,
/// other users' profiles, and Public View Preview.
class VyomUsernamePill extends StatelessWidget {
  final String username;
  final Color? accentColor;

  const VyomUsernamePill({
    super.key,
    required this.username,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final clean = username.trim().replaceFirst(RegExp(r'^@+'), '');
    if (clean.isEmpty) return const SizedBox.shrink();
    final color = accentColor ?? AppColors.primary;
    final handle = '@$clean';

    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () {
        Clipboard.setData(ClipboardData(text: handle));
        HapticFeedback.selectionClick();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Copied $handle'),
              duration: const Duration(seconds: 2),
            ),
          );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                handle,
                style: AppTextStyles.labelSm(color: color)
                    .copyWith(fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.copy_rounded,
              size: 12,
              color: color.withValues(alpha: 0.75),
            ),
          ],
        ),
      ),
    );
  }
}
