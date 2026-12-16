import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class Step12MediaIntroScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step12MediaIntroScreen({
    super.key,
    this.data,
    this.onNext,
    this.onBack,
  });

  @override
  State<Step12MediaIntroScreen> createState() => _Step12MediaIntroScreenState();
}

class _Step12MediaIntroScreenState extends State<Step12MediaIntroScreen> {
  void _handleContinue() {
    widget.data?.setStepData(12, {
      'voiceIntroPath': null,
      'videoIntroPath': null,
    });
    widget.onNext?.call();
  }

  Widget _buildMediaCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String statusBadge,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.tertiary, size: 26),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.titleSm(color: AppColors.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySm(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: Text(
                  statusBadge,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tertiary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: AppColors.tertiary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Media encoding pipelines are currently in staging. Recording will unlock in an upcoming update.',
                  style: AppTextStyles.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      stepNumber: 12,
      title: 'Voice & Video Introduction',
      subtitle: 'Optional sensory resonance features for your profile.',
      nextLabel: 'Skip & Continue',
      showSkip: true,
      onSkip: _handleContinue,
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.mic_external_on_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Sensory introductions allow connections to hear your authentic timbre and cadence. Because audio/video processing requires high-fidelity media hosting, this is completely optional and safely skippable.',
                    style: AppTextStyles.bodySm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildMediaCard(
            icon: Icons.mic_rounded,
            title: '30-Second Voice Prompt',
            subtitle: 'Record an audio snippet introducing your favorite ritual or record.',
            statusBadge: 'In Preview',
          ),
          _buildMediaCard(
            icon: Icons.videocam_rounded,
            title: '15-Second Video Snapshot',
            subtitle:
                'A spontaneous video moment capturing your natural presence.',
            statusBadge: 'In Preview',
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
