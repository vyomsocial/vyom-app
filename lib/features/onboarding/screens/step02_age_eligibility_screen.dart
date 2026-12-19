import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/adult_eligibility.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class Step02AgeEligibilityScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;
  final void Function(DateTime dob)? onDobSelected;

  const Step02AgeEligibilityScreen({
    super.key,
    this.data,
    this.onNext,
    this.onBack,
    this.onDobSelected,
  });

  @override
  State<Step02AgeEligibilityScreen> createState() =>
      _Step02AgeEligibilityScreenState();
}

class _Step02AgeEligibilityScreenState
    extends State<Step02AgeEligibilityScreen> {
  DateTime? _selectedDob;
  bool _isEligible = true;
  final TextEditingController _parentEmailController = TextEditingController();

  bool get _savedDobIsIneligible =>
      widget.data?.dateOfBirth != null &&
      !AdultEligibility.isEligibleMember(widget.data!.dateOfBirth);

  @override
  void initState() {
    super.initState();
    _selectedDob = widget.data?.dateOfBirth;
    _parentEmailController.text = widget.data?.parentGuardianEmail ?? '';
    _isEligible = AdultEligibility.isEligibleMember(_selectedDob);
  }

  @override
  void dispose() {
    _parentEmailController.dispose();
    super.dispose();
  }

  int? get _age {
    if (_selectedDob == null) return null;
    return AdultEligibility.ageOn(_selectedDob);
  }

  Future<void> _pickDate() async {
    if (_savedDobIsIneligible) return;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _selectedDob ?? AdultEligibility.latestEligibleBirthDate(asOf: now),
      firstDate: DateTime(now.year - 120, 1, 1),
      lastDate: AdultEligibility.latestEligibleBirthDate(asOf: now),
      helpText: 'SELECT YOUR DATE OF BIRTH',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme
                .copyWith(primary: AppColors.primary, onPrimary: Colors.white),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDob = picked;
        _isEligible = AdultEligibility.isEligibleMember(picked, asOf: now);
      });
      widget.onDobSelected?.call(picked);
    }
  }

  void _onNext() {
    if (AdultEligibility.isEligibleMember(_selectedDob)) {
      final parentEmail = _parentEmailController.text.trim();
      if (AdultEligibility.isTeen(_selectedDob) &&
          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(parentEmail)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Enter a valid parent or guardian email to continue.',
            ),
          ),
        );
        return;
      }
      widget.data?.setStepData(2, {
        'dateOfBirth': _selectedDob,
        'parentGuardianEmail': AdultEligibility.isTeen(_selectedDob)
            ? parentEmail
            : null,
      });
      if (widget.onNext != null) {
        widget.onNext!();
      } else {
        Navigator.pushNamed(context, RouteNames.onboardingFlow, arguments: 3);
      }
      return;
    }
    setState(() => _isEligible = false);
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      stepNumber: 2,
      title: 'Age Eligibility',
      subtitle: 'You must be at least 12 years old to use VYOM (Teen Mode applies for 12–17).',
      canProceed:
          AdultEligibility.isEligibleMember(_selectedDob) && _isEligible,
      onNext: _onNext,
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Please enter your date of birth. Users aged 12–17 use Teen Mode with safety protections; 18+ unlocks full adult features.',
            style: AppTextStyles.bodyLg(),
          ),
          const SizedBox(height: AppDimensions.spaceLg),

          // Tappable date field
          InkWell(
            onTap: _savedDobIsIneligible ? null : _pickDate,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                border: Border.all(
                  color: _selectedDob != null
                      ? AppColors.primary
                      : AppColors.outlineVariant,
                  width: _selectedDob != null ? 1.5 : 1.0,
                ),
                borderRadius: BorderRadius.circular(12),
                color: AppColors.surfaceContainerLowest,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _selectedDob == null
                          ? 'Tap to select your date of birth'
                          : '${_selectedDob!.day.toString().padLeft(2, '0')} / '
                                '${_selectedDob!.month.toString().padLeft(2, '0')} / '
                                '${_selectedDob!.year}',
                      style: _selectedDob == null
                          ? AppTextStyles.bodyMd(
                              color: AppColors.onSurfaceVariant,
                            )
                          : AppTextStyles.bodyLg(),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_drop_down_rounded,
                    color: AppColors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),

          if (_selectedDob != null) ...[
            const SizedBox(height: AppDimensions.spaceMd),
            Card(
              color: AppColors.primaryFixed,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  AppDimensions.radiusDefault,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppDimensions.spaceMd),
                child: Row(
                  children: [
                    const Icon(Icons.cake_outlined, color: AppColors.primary),
                    const SizedBox(width: AppDimensions.spaceSm),
                    Text(
                      'You are $_age years old',
                      style: AppTextStyles.titleSm(color: AppColors.primary),
                    ),
                  ],
                ),
              ),
            ),
          ],

          if (AdultEligibility.isTeen(_selectedDob)) ...[
            const SizedBox(height: AppDimensions.spaceMd),
            TextField(
              controller: _parentEmailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Parent or guardian email',
                helperText: 'Consent remains pending until verified by VYOM. Entering an email does not grant consent.',
              ),
            ),
          ],

          if (!_isEligible || _savedDobIsIneligible) ...[
            const SizedBox(height: AppDimensions.spaceMd),
            Container(
              padding: const EdgeInsets.all(AppDimensions.spaceMd),
              decoration: BoxDecoration(
                color: AppColors.errorContainer,
                borderRadius: BorderRadius.circular(
                  AppDimensions.radiusDefault,
                ),
              ),
              child: Text(
                _savedDobIsIneligible
                    ? 'This saved date of birth does not meet VYOM’s 12+ requirement. It cannot be changed in the app; contact Support & HelpDesk for age review.'
                    : 'You must be at least 12 years old to use VYOM.',
                style: AppTextStyles.bodyMd(color: AppColors.error),
              ),
            ),
          ],

          const SizedBox(height: AppDimensions.spaceLg),
          Text(
            '🔒 Your date of birth is securely stored and never shown publicly.',
            style: AppTextStyles.bodySm().copyWith(fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: AppDimensions.spaceLg),
        ],
      ),
    );
  }
}
