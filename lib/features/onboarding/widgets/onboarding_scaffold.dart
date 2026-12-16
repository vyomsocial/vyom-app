import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import 'onboarding_step_indicator.dart';

class OnboardingScaffold extends StatelessWidget {
  final int stepNumber;
  final int totalSteps;
  final String title;
  final String? subtitle;
  final Widget child;
  final VoidCallback? onNext;
  final VoidCallback? onBack;
  final String nextLabel;
  final bool isLoading;
  final bool canProceed;
  final bool showSkip;
  final VoidCallback? onSkip;

  const OnboardingScaffold({
    super.key,
    required this.stepNumber,
    this.totalSteps = 17,
    required this.title,
    this.subtitle,
    required this.child,
    this.onNext,
    this.onBack,
    this.nextLabel = 'Continue',
    this.isLoading = false,
    this.canProceed = true,
    this.showSkip = false,
    this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final skipToApp = OnboardingSkipScope.maybeOf(context)?.onSkipToApp;
    final showSkipToApp =
        skipToApp != null && stepNumber >= 3 && stepNumber < totalSteps;

    final bgCol = Theme.of(context).scaffoldBackgroundColor;
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);

    return Scaffold(
      backgroundColor: bgCol,
      appBar: AppBar(
        backgroundColor: bgCol,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: textCol,
          onPressed: () {
            if (onBack != null) {
              onBack!();
            } else {
              Navigator.maybePop(context);
            }
          },
        ),
        title: Text(
          'Step $stepNumber of $totalSteps',
          style: AppTextStyles.bodySm(color: subCol),
        ),
        centerTitle: true,
        actions: [
          if (showSkipToApp)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                onPressed: skipToApp,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Skip for now',
                  style: AppTextStyles.labelMd(color: AppColors.primary),
                ),
              ),
            ),
        ],
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.gutter,
                ),
                child: OnboardingStepIndicator(
                  currentStep: stepNumber,
                  totalSteps: totalSteps,
                ),
              ),
              const SizedBox(height: AppDimensions.spaceLg),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.gutter,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.headlineMd(color: textCol),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: AppDimensions.spaceSm),
                      Text(
                        subtitle!,
                        style: AppTextStyles.bodyMd(color: subCol),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.spaceMd),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.gutter,
                  ),
                  child: child,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.gutter,
                  AppDimensions.spaceSm,
                  AppDimensions.gutter,
                  AppDimensions.spaceMd,
                ),
                child: Column(
                  children: [
                    if (showSkip && onSkip != null)
                      TextButton(
                        onPressed: onSkip,
                        child: Text(
                          'Skip',
                          style: AppTextStyles.bodyMd(color: subCol),
                        ),
                      ),
                    PrimaryButton(
                      label: isLoading ? 'Please wait...' : nextLabel,
                      onPressed: (canProceed && !isLoading) ? onNext : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Exposes a callback to skip optional onboarding steps and enter the main app.
class OnboardingSkipScope extends InheritedWidget {
  final VoidCallback? onSkipToApp;

  const OnboardingSkipScope({
    super.key,
    required this.onSkipToApp,
    required super.child,
  });

  static OnboardingSkipScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<OnboardingSkipScope>();
  }

  @override
  bool updateShouldNotify(OnboardingSkipScope oldWidget) {
    return onSkipToApp != oldWidget.onSkipToApp;
  }
}
