import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class Step14PrivacyScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step14PrivacyScreen({super.key, this.data, this.onNext, this.onBack});

  @override
  State<Step14PrivacyScreen> createState() => _Step14PrivacyScreenState();
}

class _Step14PrivacyScreenState extends State<Step14PrivacyScreen> {
  String _profileVisibility = 'connections';
  String _photoVisibility = 'connections';
  bool _ageVisible = true;
  String _genderVisible = 'visible';
  String _pronounsVisible = 'connections';
  String _interestsVisible = 'visible';
  String _lifestyleVisible = 'connections';
  bool _onlineStatus = true;
  bool _approximateDistance = true;
  String _discoverability = 'discoverable';
  String _messagePermissions = 'connections';

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    if (d?.profileVisibility != null) {
      _profileVisibility = d!.profileVisibility!;
    }
    if (d?.photoVisibility != null) {
      _photoVisibility = d!.photoVisibility!;
    }
    if (d?.ageVisible != null) {
      _ageVisible = d!.ageVisible!;
    }
    if (d?.genderVisible != null) {
      _genderVisible = d!.genderVisible!;
    }
    if (d?.pronounsVisible != null) {
      _pronounsVisible = d!.pronounsVisible!;
    }
    if (d?.interestsVisible != null) {
      _interestsVisible = d!.interestsVisible!;
    }
    if (d?.lifestyleVisible != null) {
      _lifestyleVisible = d!.lifestyleVisible!;
    }
    if (d?.onlineStatus != null) {
      _onlineStatus = d!.onlineStatus!;
    }
    if (d?.approximateDistance != null) {
      _approximateDistance = d!.approximateDistance!;
    }
    if (d?.discoverability != null) {
      _discoverability = d!.discoverability!;
    }
    if (d?.messagePermissions != null) {
      _messagePermissions = d!.messagePermissions!;
    }
  }

  void _handleContinue() {
    widget.data?.setStepData(14, {
      'profileVisibility': _profileVisibility,
      'photoVisibility': _photoVisibility,
      'ageVisible': _ageVisible,
      'genderVisible': _genderVisible,
      'pronounsVisible': _pronounsVisible,
      'interestsVisible': _interestsVisible,
      'lifestyleVisible': _lifestyleVisible,
      'onlineStatus': _onlineStatus,
      'approximateDistance': _approximateDistance,
      'discoverability': _discoverability,
      'messagePermissions': _messagePermissions,
    });

    widget.onNext?.call();
  }

  Widget _buildDropdownControl({
    required IconData icon,
    required String title,
    required String subtitle,
    required String value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTextStyles.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          DropdownButton<String>(
            value: value,
            underline: const SizedBox.shrink(),
            onChanged: onChanged,
            items: options.map((opt) {
              return DropdownMenuItem(
                value: opt,
                child: Text(
                  opt[0].toUpperCase() + opt.substring(1),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchControl({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTextStyles.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: AppColors.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      stepNumber: 14,
      title: 'Privacy & Visibility Controls',
      subtitle: 'Determine who sees your information across the VYOM discovery network.',
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Absolute Private Data Guarantee Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.primaryFixedDim),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.security_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Zero-Exposure Safety Protocol',
                      style: AppTextStyles.titleSm(color: AppColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Your email, phone number, exact date of birth, and exact location are NEVER made public or shared with any third parties under any visibility setting.',
                  style: AppTextStyles.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _buildDropdownControl(
            icon: Icons.public_rounded,
            title: 'Overall Profile Visibility',
            subtitle: 'Who can discover your profile card',
            value: _profileVisibility,
            options: ['public', 'connections', 'private'],
            onChanged: (v) => setState(() => _profileVisibility = v!),
          ),

          _buildDropdownControl(
            icon: Icons.photo_library_outlined,
            title: 'Photo Gallery Visibility',
            subtitle: 'Control who sees full photo album',
            value: _photoVisibility,
            options: ['public', 'connections', 'private'],
            onChanged: (v) => setState(() => _photoVisibility = v!),
          ),

          _buildSwitchControl(
            icon: Icons.cake_outlined,
            title: 'Display Calculated Age',
            subtitle: 'Only displays number, never your raw DOB',
            value: _ageVisible,
            onChanged: (v) => setState(() => _ageVisible = v),
          ),

          _buildDropdownControl(
            icon: Icons.person_outline_rounded,
            title: 'Gender Visibility',
            subtitle: 'Show gender badge on profile',
            value: _genderVisible,
            options: ['visible', 'connections', 'hidden'],
            onChanged: (v) => setState(() => _genderVisible = v!),
          ),

          _buildDropdownControl(
            icon: Icons.record_voice_over_outlined,
            title: 'Pronouns Visibility',
            subtitle: 'Display pronoun tag beside name',
            value: _pronounsVisible,
            options: ['visible', 'connections', 'hidden'],
            onChanged: (v) => setState(() => _pronounsVisible = v!),
          ),

          _buildDropdownControl(
            icon: Icons.interests_outlined,
            title: 'Passions & Interests Visibility',
            subtitle: 'Display your selected interest chips',
            value: _interestsVisible,
            options: ['visible', 'connections', 'hidden'],
            onChanged: (v) => setState(() => _interestsVisible = v!),
          ),

          _buildDropdownControl(
            icon: Icons.nightlife_rounded,
            title: 'Lifestyle Details Visibility',
            subtitle: 'Routine, fitness, and diet chips',
            value: _lifestyleVisible,
            options: ['visible', 'connections', 'hidden'],
            onChanged: (v) => setState(() => _lifestyleVisible = v!),
          ),

          // Always Private: Relationship Preferences Indicator
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.lock_rounded,
                  color: AppColors.tertiary,
                  size: 22,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Relationship Preferences',
                        style: AppTextStyles.titleSm(
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Age filters, distance bounds, and deal-breakers',
                        style: AppTextStyles.bodySm(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Always Private',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.tertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          _buildSwitchControl(
            icon: Icons.circle,
            title: 'Online Activity Status',
            subtitle: 'Allow connections to see when you are active',
            value: _onlineStatus,
            onChanged: (v) => setState(() => _onlineStatus = v),
          ),

          _buildSwitchControl(
            icon: Icons.near_me_outlined,
            title: 'Approximate Distance Only',
            subtitle: 'Never shares live coordinates; only fuzzy distance',
            value: _approximateDistance,
            onChanged: (v) => setState(() => _approximateDistance = v),
          ),

          _buildDropdownControl(
            icon: Icons.travel_explore_rounded,
            title: 'Algorithmic Discoverability',
            subtitle: 'How active your card is in recommendations',
            value: _discoverability,
            options: ['discoverable', 'limited', 'hidden'],
            onChanged: (v) => setState(() => _discoverability = v!),
          ),

          _buildDropdownControl(
            icon: Icons.mark_chat_read_outlined,
            title: 'Direct Messaging Permission',
            subtitle: 'Who can initiate incoming conversations',
            value: _messagePermissions,
            options: ['everyone', 'connections', 'nobody'],
            onChanged: (v) => setState(() => _messagePermissions = v!),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
