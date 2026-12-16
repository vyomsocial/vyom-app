import 'package:flutter/material.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../core/widgets/images/vyom_network_image.dart';

/// Complete Your Profile / Onboarding Wizard Screen
/// Allows new users to craft their identity, upload photo, set passions, and save to Supabase.
class CreateProfileWizardScreen extends StatefulWidget {
  const CreateProfileWizardScreen({super.key});

  @override
  State<CreateProfileWizardScreen> createState() =>
      _CreateProfileWizardScreenState();
}

class _CreateProfileWizardScreenState extends State<CreateProfileWizardScreen> {
  int _currentStep = 0;
  bool _isLoading = false;

  // Controllers
  final _nameController = TextEditingController();
  final _cityController = TextEditingController(text: 'Milan, Italy');
  final _professionController = TextEditingController(
    text: 'Architect & Spatial Designer',
  );
  final _companyController = TextEditingController(text: 'Studio Vyom');
  final _bioController = TextEditingController(
    text: 'Appreciator of brutalist forms, analog synthesizer archives, and spontaneous espresso flights across Navigli.',
  );

  int _age = 26;
  String _gender = 'Woman';
  String _intention = 'Intentional Long-Term Romance';
  String _selectedAvatar = AssetConstants.elenaPortrait;

  final List<String> _availableAvatars = [
    AssetConstants.elenaPortrait,
    AssetConstants.mayaPortrait,
    AssetConstants.julianPortrait,
    AssetConstants.welcomeWoman,
    'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=800&q=80',
    'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=800&q=80',
  ];

  final List<String> _selectedPassions = [
    'Architecture',
    'Minimalism',
    'Jazz',
    'Contemporary Art',
  ];

  final List<String> _allPassions = [
    'Architecture',
    'Minimalism',
    'Jazz',
    'Contemporary Art',
    'Natural Wine',
    'Ceramics',
    'Alpine Hiking',
    'Vinyl Records',
    'Mindfulness',
    'Modernist Poetry',
    'Espresso',
    'Cinema & 35mm',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _cityController.dispose();
    _professionController.dispose();
    _companyController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep == 0 && _nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Please enter your name to proceed.'),
        ),
      );
      return;
    }

    if (_currentStep < 2) {
      setState(() {
        _currentStep++;
      });
    } else {
      _saveProfile();
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
    } else {
      Navigator.maybePop(context);
    }
  }

  Future<void> _saveProfile() async {
    setState(() {
      _isLoading = true;
    });

    final success = await DatabaseService.instance.updateUserProfile(
      fullName: _nameController.text.trim().isEmpty
          ? 'Julian Carter'
          : _nameController.text.trim(),
      age: _age,
      profession: _professionController.text.trim(),
      company: _companyController.text.trim(),
      location: _cityController.text.trim(),
      bio: _bioController.text.trim(),
      avatarUrl: _selectedAvatar,
      tags: _selectedPassions,
      archetype: 'The Empathetic Strategist',
    );

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primary,
          content: Text(
            'Profile created! Welcome to VYOM, ${_nameController.text.trim()}',
          ),
        ),
      );
    }

    Navigator.pushNamedAndRemoveUntil(
      context,
      RouteNames.mainShell,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgCol = Theme.of(context).scaffoldBackgroundColor;
    final textCol = ThemeController.textColor(context);

    return Scaffold(
      backgroundColor: bgCol,
      appBar: AppBar(
        backgroundColor: bgCol,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: _previousStep,
        ),
        title: Text(
          'Craft Your Identity',
          style: AppTextStyles.titleSm(color: textCol),
        ),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pushNamedAndRemoveUntil(
                context,
                RouteNames.mainShell,
                (route) => false,
              );
            },
            child: Text(
              'Skip',
              style: AppTextStyles.labelInteractive(color: AppColors.outline),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Progress Bar
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.gutter,
                vertical: 8,
              ),
              child: Row(
                children: List.generate(3, (index) {
                  final isActive = index <= _currentStep;
                  return Expanded(
                    child: Container(
                      margin: EdgeInsets.only(right: index < 2 ? 6 : 0),
                      height: 4,
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppColors.primary
                            : AppColors.surfaceContainerLow,
                        borderRadius: AppDimensions.roundedFull,
                      ),
                    ),
                  );
                }),
              ),
            ),

            // Step Title & Description
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.gutter,
                vertical: 8,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'STEP ${_currentStep + 1} OF 3',
                    style: AppTextStyles.labelCaps(color: AppColors.primary),
                  ),
                  Text(
                    _stepSubtitle(_currentStep),
                    style: AppTextStyles.labelSm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),

            // Form Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppDimensions.gutter),
                child: _buildCurrentStepContent(),
              ),
            ),

            // Bottom CTA Ribbon
            Padding(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              child: PrimaryButton(
                label: _isLoading
                    ? 'Saving Profile...'
                    : (_currentStep == 2
                          ? 'Complete & Enter VYOM'
                          : 'Continue'),
                icon: _currentStep == 2
                    ? Icons.check_circle_outline
                    : Icons.arrow_forward,
                onPressed: _isLoading ? () {} : _nextStep,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _stepSubtitle(int step) {
    switch (step) {
      case 0:
        return 'The Foundations';
      case 1:
        return 'Craft & Passions';
      case 2:
        return 'Intentions & Cover';
      default:
        return '';
    }
  }

  Widget _buildCurrentStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildStepOneFoundations();
      case 1:
        return _buildStepTwoCraft();
      case 2:
        return _buildStepThreeIntentions();
      default:
        return const SizedBox.shrink();
    }
  }

  // STEP 1: Foundations
  Widget _buildStepOneFoundations() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'What shall we call you?',
          style: AppTextStyles.headlineSm(color: AppColors.onSurface),
        ),
        const SizedBox(height: 6),
        Text(
          'Your first name will be visible to your curated matches.',
          style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 20),

        TextField(
          controller: _nameController,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Full or Chosen Name',
            hintText: 'e.g. Julian Carter',
            prefixIcon: const Icon(
              Icons.person_outline,
              color: AppColors.primary,
            ),
            border: OutlineInputBorder(
              borderRadius: AppDimensions.roundedDefault,
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Age Selection
        VyomCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Age',
                    style: AppTextStyles.titleSm(color: AppColors.onSurface),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryFixed,
                      borderRadius: AppDimensions.roundedFull,
                    ),
                    child: Text(
                      '$_age years',
                      style: AppTextStyles.labelInteractive(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              Slider(
                value: _age.toDouble(),
                min: 18,
                max: 75,
                divisions: 57,
                activeColor: AppColors.primary,
                inactiveColor: AppColors.surfaceContainerLow,
                onChanged: (val) {
                  setState(() {
                    _age = val.round();
                  });
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Gender Identity
        Text(
          'Gender Identity',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        const SizedBox(height: 8),
        Row(
          children: ['Woman', 'Man', 'Non-Binary'].map((g) {
            final isSelected = _gender == g;
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _gender = g),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : Colors.white,
                    borderRadius: AppDimensions.roundedDefault,
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.outlineVariant,
                    ),
                  ),
                  child: Text(
                    g,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.labelInteractive(
                      color: isSelected ? Colors.white : AppColors.onSurface,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),

        // City
        TextField(
          controller: _cityController,
          decoration: InputDecoration(
            labelText: 'Primary Residence / City',
            hintText: 'e.g. Milan, Italy',
            prefixIcon: const Icon(
              Icons.location_on_outlined,
              color: AppColors.primary,
            ),
            border: OutlineInputBorder(
              borderRadius: AppDimensions.roundedDefault,
            ),
          ),
        ),
      ],
    );
  }

  // STEP 2: Craft & Passions
  Widget _buildStepTwoCraft() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Your Craft & Aesthetics',
          style: AppTextStyles.headlineSm(color: AppColors.onSurface),
        ),
        const SizedBox(height: 6),
        Text(
          'VYOM connects minds that take pride in what they create and cherish.',
          style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 20),

        TextField(
          controller: _professionController,
          decoration: InputDecoration(
            labelText: 'Vocation or Passion',
            hintText: 'e.g. Architect & Spatial Designer',
            prefixIcon: const Icon(
              Icons.work_outline,
              color: AppColors.primary,
            ),
            border: OutlineInputBorder(
              borderRadius: AppDimensions.roundedDefault,
            ),
          ),
        ),
        const SizedBox(height: 14),

        TextField(
          controller: _companyController,
          decoration: InputDecoration(
            labelText: 'Studio, Atelier or Company (Optional)',
            hintText: 'e.g. Studio Vance Milan',
            prefixIcon: const Icon(
              Icons.business_outlined,
              color: AppColors.primary,
            ),
            border: OutlineInputBorder(
              borderRadius: AppDimensions.roundedDefault,
            ),
          ),
        ),
        const SizedBox(height: 24),

        Text(
          'Select Your Passions & Sensibilities',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        const SizedBox(height: 6),
        Text(
          'Pick at least 3 to calibrate your compatibility synastry.',
          style: AppTextStyles.labelSm(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 12),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _allPassions.map((passion) {
            final isSelected = _selectedPassions.contains(passion);
            return FilterChip(
              selected: isSelected,
              label: Text(passion),
              labelStyle: AppTextStyles.labelInteractive(
                color: isSelected
                    ? Colors.white
                    : Theme.of(context).colorScheme.onSurface,
              ),
              selectedColor: AppColors.primary,
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .surfaceContainerLow,
              checkmarkColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: AppDimensions.roundedFull,
                side: BorderSide(
                  color: isSelected
                      ? AppColors.primary
                      : Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              onSelected: (selected) {
                setState(() {
                  if (selected) {
                    _selectedPassions.add(passion);
                  } else {
                    _selectedPassions.remove(passion);
                  }
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  // STEP 3: Intentions & Cover Photo
  Widget _buildStepThreeIntentions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Cover Photo & Intentions',
          style: AppTextStyles.headlineSm(color: AppColors.onSurface),
        ),
        const SizedBox(height: 6),
        Text(
          'Choose your signature portrait and declare your romantic intention.',
          style: AppTextStyles.bodySm(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 20),

        // Avatar Picker
        Text(
          'Choose Signature Portrait',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _availableAvatars.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, idx) {
              final url = _availableAvatars[idx];
              final isChosen = _selectedAvatar == url;
              return GestureDetector(
                onTap: () => setState(() => _selectedAvatar = url),
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    borderRadius: AppDimensions.roundedDefault,
                    border: Border.all(
                      color: isChosen ? AppColors.primary : Colors.transparent,
                      width: 3,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: VyomNetworkImage(
                      imageUrl: url,
                      fit: BoxFit.cover,
                      errorWidget: Container(
                        color: AppColors.surfaceContainerLow,
                        child: const Icon(
                          Icons.person,
                          color: AppColors.outline,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 24),

        // Intentions Selector
        Text(
          'Dating Intention',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        const SizedBox(height: 10),
        Column(
          children:
              [
                'Intentional Long-Term Romance',
                'Curated Companionship',
                'Deep Synastry & Life Partnership',
              ].map((intent) {
                final isChosen = _intention == intent;
                return GestureDetector(
                  onTap: () => setState(() => _intention = intent),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isChosen ? AppColors.primaryFixed : Colors.white,
                      borderRadius: AppDimensions.roundedDefault,
                      border: Border.all(
                        color: isChosen
                            ? AppColors.primary
                            : AppColors.outlineVariant,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isChosen
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: isChosen
                              ? AppColors.primary
                              : AppColors.outline,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            intent,
                            style:
                                AppTextStyles.bodySm(color: AppColors.onSurface)
                                    .copyWith(
                                      fontWeight: isChosen
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
        ),
        const SizedBox(height: 20),

        // Bio
        TextField(
          controller: _bioController,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: 'About You (Sensibilities & Worldview)',
            hintText: 'Share a glimpse into what captivates your thoughts...',
            border: OutlineInputBorder(
              borderRadius: AppDimensions.roundedDefault,
            ),
          ),
        ),
      ],
    );
  }
}
