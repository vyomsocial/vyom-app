import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/buttons/primary_button.dart';

/// Intentions Selection Screen (Step 2 of 4)
/// Direct reproduction of Google Stitch authentication_onboarding_light_mode_vyom.
class IntentionsScreen extends StatefulWidget {
  const IntentionsScreen({super.key});

  @override
  State<IntentionsScreen> createState() => _IntentionsScreenState();
}

class _IntentionsScreenState extends State<IntentionsScreen> {
  final Set<int> _selectedIndices = {0};

  final List<Map<String, dynamic>> _intentions = [
    {
      'title': 'Serious Relationship',
      'subtitle': 'Looking for a committed, long-term partner',
      'icon': Icons.favorite,
    },
    {
      'title': 'Casual Dating',
      'subtitle': 'Meeting new people and seeing where it goes',
      'icon': Icons.local_fire_department,
    },
    {
      'title': 'Friendship',
      'subtitle': 'Making genuine friends and social connections',
      'icon': Icons.auto_awesome,
    },
    {
      'title': 'Still Exploring',
      'subtitle': 'Open to great conversations and natural chemistry',
      'icon': Icons.wine_bar,
    },
  ];

  @override
  Widget build(BuildContext context) {
    final bgCol = Theme.of(context).scaffoldBackgroundColor;
    final subCol = ThemeController.subtextColor(context);
    final borderCol = ThemeController.borderColor(context);

    return Scaffold(
      backgroundColor: bgCol,
      appBar: AppBar(
        backgroundColor: bgCol,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new,
            size: 20,
            color: ThemeController.textColor(context),
          ),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Step 2 of 4 • Intentions',
          style: AppTextStyles.labelCaps(color: subCol),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.margin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),

              // Progress Bar
              Container(
                height: 6,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: borderCol,
                  borderRadius: AppDimensions.roundedFull,
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: 0.5, // Step 2 of 4
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: AppDimensions.roundedFull,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Question Heading
              Text(
                'What are you looking for?',
                style: AppTextStyles.headlineLgMobile(
                  color: ThemeController.textColor(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select up to 2 goals so VYOM can show you better matches.',
                style: AppTextStyles.bodyMd(
                  color: ThemeController.subtextColor(context),
                ),
              ),
              const SizedBox(height: 24),

              // Intentions List
              Expanded(
                child: ListView.separated(
                  itemCount: _intentions.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = _intentions[index];
                    final isSelected = _selectedIndices.contains(index);

                    return InkWell(
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            if (_selectedIndices.length > 1) {
                              _selectedIndices.remove(index);
                            }
                          } else {
                            if (_selectedIndices.length < 2) {
                              _selectedIndices.add(index);
                            }
                          }
                        });
                      },
                      borderRadius: AppDimensions.roundedDefault,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.all(AppDimensions.gutter),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFFFF0F4)
                              : AppColors.surfaceContainerLowest,
                          borderRadius: AppDimensions.roundedDefault,
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.outlineVariant,
                            width: isSelected ? 1.8 : 1.0,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.12,
                                    ),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : AppDimensions.softShadow,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primaryFixed
                                    : AppColors.surfaceContainerLow,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                item['icon'] as IconData,
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.tertiary,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item['title'] as String,
                                    style: AppTextStyles.titleSm(
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item['subtitle'] as String,
                                    style: AppTextStyles.bodySm(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? AppColors.primary
                                    : Colors.transparent,
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.outlineVariant,
                                  width: 1.5,
                                ),
                              ),
                              child: isSelected
                                  ? const Icon(
                                      Icons.check,
                                      size: 16,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Continue Button
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: PrimaryButton(
                  label: 'Continue',
                  onPressed: () {
                    Navigator.pushNamed(context, RouteNames.selfieVerification);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
