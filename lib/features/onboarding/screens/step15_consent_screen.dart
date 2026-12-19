import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/adult_eligibility.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class Step15ConsentScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step15ConsentScreen({super.key, this.data, this.onNext, this.onBack});

  @override
  State<Step15ConsentScreen> createState() => _Step15ConsentScreenState();
}

class _Step15ConsentScreenState extends State<Step15ConsentScreen> {
  bool _consentTerms = false;
  bool _consentPrivacy = false;
  bool _consentMatching = false;
  bool _consentUpdates = false;

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    if (d != null) {
      _consentTerms = d.consentTerms;
      _consentPrivacy = d.consentPrivacy;
      _consentMatching = AdultEligibility.isTeen(d.dateOfBirth)
          ? false
          : d.consentMatching;
      _consentUpdates = d.consentUpdates;
    }
  }

  void _handleContinue() {
    if (!_consentTerms || !_consentPrivacy) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please accept the Terms of Service and Privacy Notice to proceed.',
          ),
        ),
      );
      return;
    }

    widget.data?.setStepData(15, {
      'consentTerms': _consentTerms,
      'consentPrivacy': _consentPrivacy,
      'consentMatching': _consentMatching,
      'consentUpdates': _consentUpdates,
    });

    widget.onNext?.call();
  }

  void _showNoticeDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          title,
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        content: SingleChildScrollView(
          child: Text(
            content,
            style: AppTextStyles.bodyMd(color: AppColors.onSurfaceVariant),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canProceed = _consentTerms && _consentPrivacy;
    final isTeen = AdultEligibility.isTeen(widget.data?.dateOfBirth);

    return OnboardingScaffold(
      stepNumber: 15,
      title: 'Consent & Data Transparency',
      subtitle:
          'Clear, granular data protection governed under the DPDP framework.',
      nextLabel: 'Accept & Proceed',
      canProceed: canProceed,
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Informational Summary Cards
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '1. What We Collect & Process',
                  style: AppTextStyles.titleSm(color: AppColors.primary),
                ),
                const SizedBox(height: 6),
                Text(
                  '• Identity details: Full name, verified age, and profile photography.\n'
                  '• Self-reported preferences: Lifestyle, hobbies, and communication style. Dating preferences are collected only for adults.\n'
                  '• Technical identifiers: Encrypted authentication credentials and security telemetry.',
                  style: AppTextStyles.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '2. How Recommendations Operate',
                  style: AppTextStyles.titleSm(color: AppColors.primary),
                ),
                const SizedBox(height: 6),
                Text(
                  isTeen
                      ? 'Social features use your profile and community choices to support age-appropriate experiences. We never sell personal data or broker contact info.'
                      : 'Our recommendation engine uses shared passions, conversational cadence, and mutual relationship pace. We never sell personal data or broker contact info.',
                  style: AppTextStyles.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '3. Your Rights & Data Autonomy',
                  style: AppTextStyles.titleSm(color: AppColors.primary),
                ),
                const SizedBox(height: 6),
                Text(
                  '• Right to Access & Correction: View and edit all profile records anytime in Settings.\n'
                  '• Right to Withdraw Consent: Optional consents can be toggled off instantly.\n'
                  '• Right to Erasure: Permanent account deletion purges your private data and media vault.',
                  style: AppTextStyles.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text(
            'Granular Consents',
            style: AppTextStyles.titleSm(color: AppColors.onSurface),
          ),
          const SizedBox(height: 12),

          // Mandatory Consents (Never bundled into single checkbox)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: CheckboxListTile(
              activeColor: AppColors.primary,
              value: _consentTerms,
              onChanged: (v) => setState(() => _consentTerms = v ?? false),
              title: Text(
                'Terms of Service * (Required)',
                style: AppTextStyles.titleSm(color: AppColors.onSurface),
              ),
              subtitle: Text(
                isTeen
                    ? 'I confirm that my date of birth is accurate and agree to follow the VYOM Terms of Service.'
                    : 'I confirm that I meet VYOM age eligibility and agree to follow the Terms of Service.',
                style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
              ),
              secondary: IconButton(
                icon: const Icon(
                  Icons.open_in_new_rounded,
                  size: 20,
                  color: AppColors.primary,
                ),
                onPressed: () => _showNoticeDialog(
                  'Terms of Service Summary',
                  'VYOM is for users aged 12 and older. Users aged 12–17 receive Teen Mode social features; dating and matchmaking are restricted to adults aged 18 and older.',
                ),
              ),
            ),
          ),

          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: CheckboxListTile(
              activeColor: AppColors.primary,
              value: _consentPrivacy,
              onChanged: (v) => setState(() => _consentPrivacy = v ?? false),
              title: Text(
                'Privacy Policy & DPDP Notice * (Required)',
                style: AppTextStyles.titleSm(color: AppColors.onSurface),
              ),
              subtitle: Text(
                'I have reviewed the Privacy Policy and consent to the secure collection of my profile details.',
                style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
              ),
              secondary: IconButton(
                icon: const Icon(
                  Icons.open_in_new_rounded,
                  size: 20,
                  color: AppColors.primary,
                ),
                onPressed: () => _showNoticeDialog(
                  'Privacy Policy & Notice',
                  'In compliance with Indian Digital Personal Data Protection (DPDP) standards, your data is processed only for discovery purposes. Sensitive items remain strictly private.',
                ),
              ),
            ),
          ),

          // Optional Consents (Never preselected)
          if (!isTeen)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: CheckboxListTile(
                activeColor: AppColors.primary,
                value: _consentMatching,
                onChanged: (v) => setState(() => _consentMatching = v ?? false),
                title: Text(
                  'Personalized Neural Synastry (Optional)',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                subtitle: Text(
                  'Allow the AI wingman engine to evaluate profile harmony and suggest curated matches.',
                  style: AppTextStyles.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
            ),

          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: CheckboxListTile(
              activeColor: AppColors.primary,
              value: _consentUpdates,
              onChanged: (v) => setState(() => _consentUpdates = v ?? false),
              title: Text(
                'VIP Events & Concierge Updates (Optional)',
                style: AppTextStyles.titleSm(color: AppColors.onSurface),
              ),
              subtitle: Text(
                'Receive invites to curated singles retreats, supper clubs, and product improvements.',
                style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
