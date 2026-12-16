import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';

class VyomTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String label;
  final String? hint;
  final int maxLines;
  final int? maxLength;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? suffixIcon;
  final Widget? prefixIcon;
  final bool enabled;
  final void Function(String)? onChanged;

  const VyomTextField({
    super.key,
    this.controller,
    required this.label,
    this.hint,
    this.maxLines = 1,
    this.maxLength,
    this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.suffixIcon,
    this.prefixIcon,
    this.enabled = true,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);
    final fillCol = ThemeController.isDark(context)
        ? const Color(0xFF231F2A)
        : AppColors.surfaceContainerLowest;

    final baseStyle = AppTextStyles.bodyLg(color: textCol);

    final borderRadius = BorderRadius.circular(12);
    final defaultBorder = OutlineInputBorder(
      borderRadius: borderRadius,
      borderSide: BorderSide(color: borderCol),
    );
    final focusedBorder = OutlineInputBorder(
      borderRadius: borderRadius,
      borderSide: BorderSide(color: accentCol, width: 1.5),
    );
    final errorBorder = OutlineInputBorder(
      borderRadius: borderRadius,
      borderSide: const BorderSide(color: AppColors.error),
    );
    final disabledBorder = OutlineInputBorder(
      borderRadius: borderRadius,
      borderSide: BorderSide(color: borderCol.withValues(alpha: 0.5)),
    );

    return TextFormField(
      controller: controller,
      maxLines: obscureText ? 1 : maxLines,
      maxLength: maxLength,
      validator: validator,
      keyboardType: keyboardType,
      obscureText: obscureText,
      enabled: enabled,
      onChanged: onChanged,
      style: baseStyle,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: AppTextStyles.labelMd(color: subCol),
        hintStyle: AppTextStyles.bodyLg(color: subCol.withValues(alpha: 0.7)),
        suffixIcon: suffixIcon,
        prefixIcon: prefixIcon,
        border: defaultBorder,
        enabledBorder: defaultBorder,
        focusedBorder: focusedBorder,
        errorBorder: errorBorder,
        focusedErrorBorder: errorBorder,
        disabledBorder: disabledBorder,
        filled: true,
        fillColor: fillCol,
        counterText: maxLength != null ? null : '',
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
    );
  }
}
