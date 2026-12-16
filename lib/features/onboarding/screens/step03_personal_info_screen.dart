import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';
import '../widgets/vyom_text_field.dart';

class Step03PersonalInfoScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step03PersonalInfoScreen({
    super.key,
    this.data,
    this.onNext,
    this.onBack,
  });

  @override
  State<Step03PersonalInfoScreen> createState() =>
      _Step03PersonalInfoScreenState();
}

class _Step03PersonalInfoScreenState extends State<Step03PersonalInfoScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _displayNameController;
  late final TextEditingController _cityController;
  late final TextEditingController _stateController;
  late final TextEditingController _countryController;
  late final TextEditingController _hometownController;
  late final TextEditingController _professionController;
  late final TextEditingController _jobTitleController;
  late final TextEditingController _headlineController;
  late final TextEditingController _customPronounController;

  String? _selectedGender;
  String? _selectedPronoun;
  String? _selectedEducation;
  String? _selectedIndustry;
  String? _selectedWorkMode;
  final Set<String> _selectedLanguages = {};

  final List<String> _genders = [
    'Woman',
    'Man',
    'Non-binary',
    'Genderqueer',
    'Transgender',
    'Intersex',
    'Other',
    'Prefer not to say',
  ];

  final List<String> _pronouns = ['she/her', 'he/him', 'they/them', 'Custom'];

  final List<String> _languagesList = [
    'English',
    'Hindi',
    'Bengali',
    'Tamil',
    'Telugu',
    'Marathi',
    'Gujarati',
    'Punjabi',
    'Kannada',
    'Malayalam',
    'Spanish',
    'French',
    'German',
    'Mandarin',
    'Japanese',
    'Arabic',
    'Portuguese',
    'Russian',
    'Korean',
    'Italian',
  ];

  final List<String> _educationLevels = [
    "High School",
    "Diploma",
    "Bachelor's Degree",
    "Master's Degree",
    "Doctorate / PhD",
    "Vocational / Trade",
    "Other",
  ];

  final List<String> _industries = [
    'Technology & AI',
    'Design & Architecture',
    'Healthcare & Medicine',
    'Finance & Venture Capital',
    'Creative Arts & Media',
    'Education & Research',
    'Legal & Policy',
    'Engineering',
    'Entrepreneurship',
    'Hospitality & Culinary',
    'Non-profit & Social Impact',
    'Other',
  ];

  final List<String> _workModes = [
    'Remote',
    'Hybrid',
    'In-office',
    'Freelance',
    'Student',
    'Not currently working',
  ];

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    _displayNameController = TextEditingController(text: d?.displayName ?? '');
    _cityController = TextEditingController(text: d?.city ?? '');
    _stateController = TextEditingController(text: d?.state ?? '');
    _countryController = TextEditingController(text: d?.country ?? '');
    _hometownController = TextEditingController(text: d?.hometown ?? '');
    _professionController = TextEditingController(text: d?.profession ?? '');
    _jobTitleController = TextEditingController(text: d?.jobTitle ?? '');
    _headlineController = TextEditingController(text: d?.headline ?? '');
    _customPronounController = TextEditingController();

    _selectedGender = d?.gender;
    _selectedPronoun = d?.pronouns;
    _selectedEducation = d?.education;
    _selectedIndustry = d?.industry;
    _selectedWorkMode = d?.workMode;
    if (d?.languages != null) {
      _selectedLanguages.addAll(d!.languages);
    } else {
      _selectedLanguages.add('English');
    }
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _countryController.dispose();
    _hometownController.dispose();
    _professionController.dispose();
    _jobTitleController.dispose();
    _headlineController.dispose();
    _customPronounController.dispose();
    super.dispose();
  }

  void _handleContinue() {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedGender == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a gender option to continue'),
        ),
      );
      return;
    }

    final pronoun = _selectedPronoun == 'Custom'
        ? _customPronounController.text.trim()
        : _selectedPronoun;

    widget.data?.setStepData(3, {
      'displayName': _displayNameController.text.trim(),
      'gender': _selectedGender,
      'pronouns': pronoun,
      'city': _cityController.text.trim(),
      'state': _stateController.text.trim(),
      'country': _countryController.text.trim(),
      'hometown': _hometownController.text.trim(),
      'languages': _selectedLanguages.toList(),
      'education': _selectedEducation,
      'profession': _professionController.text.trim(),
      'industry': _selectedIndustry,
      'jobTitle': _jobTitleController.text.trim(),
      'workMode': _selectedWorkMode,
      'headline': _headlineController.text.trim(),
    });

    widget.onNext?.call();
  }

  Widget _buildSectionHeader(String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.titleSm(color: AppColors.onSurface)),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      stepNumber: 3,
      title: 'Personal Information',
      subtitle:
          'Build your primary identity. Only the basics are public by default.',
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader('Identity & Name'),
            VyomTextField(
              controller: _displayNameController,
              label: 'Display Name *',
              hint: 'e.g. Maya or Elena',
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Display name is required'
                  : null,
            ),
            const SizedBox(height: 16),
            Text(
              'Gender *',
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _genders.map((g) {
                final isSelected = _selectedGender == g;
                return ChoiceChip(
                  label: Text(g),
                  selected: isSelected,
                  selectedColor: AppColors.primaryContainer,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : AppColors.onSurface,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  ),
                  onSelected: (selected) {
                    setState(() {
                      _selectedGender = selected ? g : null;
                    });
                  },
                );
              }).toList(),
            ),

            const SizedBox(height: 16),
            Text(
              'Pronouns (Optional)',
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _pronouns.map((p) {
                final isSelected = _selectedPronoun == p;
                return ChoiceChip(
                  label: Text(p),
                  selected: isSelected,
                  selectedColor: AppColors.primaryContainer,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : AppColors.onSurface,
                  ),
                  onSelected: (selected) {
                    setState(() {
                      _selectedPronoun = selected ? p : null;
                    });
                  },
                );
              }).toList(),
            ),
            if (_selectedPronoun == 'Custom') ...[
              const SizedBox(height: 8),
              VyomTextField(
                controller: _customPronounController,
                label: 'Custom Pronouns',
                hint: 'e.g. ze/zir',
              ),
            ],

            _buildSectionHeader(
              'Location',
              subtitle: 'No exact home address is collected.',
            ),
            VyomTextField(
              controller: _cityController,
              label: 'Current City *',
              hint: 'e.g. Mumbai, London, New York',
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'City is required' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: VyomTextField(
                    controller: _stateController,
                    label: 'State / Province',
                    hint: 'e.g. Maharashtra',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: VyomTextField(
                    controller: _countryController,
                    label: 'Country *',
                    hint: 'e.g. India',
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Country is required'
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            VyomTextField(
              controller: _hometownController,
              label: 'Hometown (Optional)',
              hint: 'Where you originally grew up',
            ),

            _buildSectionHeader('Languages Spoken'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _languagesList.map((lang) {
                final isSelected = _selectedLanguages.contains(lang);
                return FilterChip(
                  label: Text(lang),
                  selected: isSelected,
                  selectedColor: AppColors.primaryFixed,
                  checkmarkColor: AppColors.primary,
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _selectedLanguages.add(lang);
                      } else {
                        _selectedLanguages.remove(lang);
                      }
                    });
                  },
                );
              }).toList(),
            ),

            _buildSectionHeader('Education & Career'),
            DropdownButtonFormField<String>(
              initialValue: _selectedEducation,
              decoration: InputDecoration(
                labelText: 'Education Level',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: _educationLevels
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (v) => setState(() => _selectedEducation = v),
            ),
            const SizedBox(height: 12),
            VyomTextField(
              controller: _professionController,
              label: 'Profession',
              hint: 'e.g. Architectural Designer, Software Engineer',
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedIndustry,
              decoration: InputDecoration(
                labelText: 'Industry',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: _industries
                  .map((i) => DropdownMenuItem(value: i, child: Text(i)))
                  .toList(),
              onChanged: (v) => setState(() => _selectedIndustry = v),
            ),
            const SizedBox(height: 12),
            VyomTextField(
              controller: _jobTitleController,
              label: 'Job Title (Optional)',
              hint: 'e.g. Lead Product Architect',
            ),
            const SizedBox(height: 12),
            Text(
              'Work Mode',
              style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _workModes.map((w) {
                final isSelected = _selectedWorkMode == w;
                return ChoiceChip(
                  label: Text(w),
                  selected: isSelected,
                  selectedColor: AppColors.primaryContainer,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : AppColors.onSurface,
                  ),
                  onSelected: (selected) =>
                      setState(() => _selectedWorkMode = selected ? w : null),
                );
              }).toList(),
            ),

            _buildSectionHeader('Profile Headline'),
            VyomTextField(
              controller: _headlineController,
              label: 'Headline (Max 100 characters)',
              hint: 'Architectural Designer • Indie Vinyl Lover',
              maxLength: 100,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
