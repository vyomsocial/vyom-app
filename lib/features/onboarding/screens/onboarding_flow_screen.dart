import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/adult_eligibility.dart';
import '../../../models/user_profile_model.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';
import 'quick_signup_setup_screen.dart';
import 'step01_account_setup_screen.dart';
import 'step02_age_eligibility_screen.dart';
import 'step03_personal_info_screen.dart';
import 'step04_about_me_screen.dart';
import 'step05_personality_screen.dart';
import 'step06_interests_screen.dart';
import 'step07_lifestyle_screen.dart';
import 'step08_relationship_prefs_screen.dart';
import 'step09_social_discovery_screen.dart';
import 'step10_physical_profile_screen.dart';
import 'step11_photos_screen.dart';
import 'step12_media_intro_screen.dart';
import 'step13_prompts_screen.dart';
import 'step14_privacy_screen.dart';
import 'step15_consent_screen.dart';
import 'step16_preview_screen.dart';
import 'step17_review_submit_screen.dart';

/// Master Onboarding Flow Controller managing seamless multi-step onboarding (Steps 1 to 17).
/// Handles step resumption from persistence layer, backward/forward navigation, and data synchronization.
class OnboardingFlowScreen extends StatefulWidget {
  final int initialStep;

  const OnboardingFlowScreen({super.key, this.initialStep = 1});

  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  late final PageController _pageController;
  late final OnboardingData _onboardingData;
  int _currentStepIndex = 0; // 0-indexed (0 to 16)

  @override
  void initState() {
    super.initState();
    _currentStepIndex = (widget.initialStep - 1).clamp(0, 16);
    _pageController = PageController(initialPage: _currentStepIndex);
    _onboardingData = OnboardingData();
    _loadPersistedProgress();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _onboardingData.dispose();
    super.dispose();
  }

  Future<void> _loadPersistedProgress() async {
    try {
      await ProfileService.instance.initialize();
      final progress = await ProfileService.instance.getOnboardingStatus();
      final profile = ProfileService.instance.cachedProfile;
      final savedDob = profile?.userProfile?.dateOfBirthPrivate;
      _onboardingData.dateOfBirth = savedDob;

      if (!AdultEligibility.isEligibleMember(savedDob)) {
        _currentStepIndex = 1;
        _pageController.jumpToPage(1);
        return;
      }

      if (progress?.completionStatus == 'completed') {
        if (mounted) {
          Navigator.of(context)
              .pushNamedAndRemoveUntil(RouteNames.mainShell, (route) => false);
        }
        return;
      }
      if (progress == null || progress.completionStatus == 'not_started') {
        await ProfileService.instance.updateOnboardingStep(
          step: _currentStepIndex + 1,
          status: 'in_progress',
        );
      }
      if (profile != null) {
        final u = profile.userProfile;
        if (u != null) {
          _onboardingData.displayName = u.displayName;
          _onboardingData.city = u.city;
          _onboardingData.state = u.state;
          _onboardingData.country = u.country;
          _onboardingData.hometown = u.hometown;
          _onboardingData.languages = u.languages;
          _onboardingData.education = u.education;
          _onboardingData.profession = u.profession;
          _onboardingData.industry = u.industry;
          _onboardingData.jobTitle = u.jobTitle;
          _onboardingData.workMode = u.workMode;
          _onboardingData.headline = u.headline;
          _onboardingData.bio = u.bio;
          _onboardingData.shortBio = u.shortBio;
          _onboardingData.personalIntro = u.personalIntro;
          _onboardingData.aboutMe = u.aboutMe;
          _onboardingData.thingsIEnjoy = u.thingsIEnjoy;
          _onboardingData.personalStrengths = u.personalStrengths;
          _onboardingData.whatMakesHappy = u.whatMakesHappy;
          _onboardingData.idealWeekend = u.idealWeekend;
          _onboardingData.whatPeopleKnow = u.whatPeopleKnow;
          _onboardingData.gender = u.gender;
          _onboardingData.pronouns = u.pronouns;
          _onboardingData.dateOfBirth = u.dateOfBirthPrivate;
        }

        final p = profile.personalityProfile;
        if (p != null) {
          _onboardingData.energyType = p.energyType;
          _onboardingData.calmVsEnergetic =
              p.calmVsEnergetic?.toDouble() ?? 3.0;
          _onboardingData.spontaneousVsPlanner =
              p.spontaneousVsPlanner?.toDouble() ?? 3.0;
          _onboardingData.socialVsPrivate =
              p.socialVsPrivate?.toDouble() ?? 3.0;
          _onboardingData.creativeVsAnalytical =
              p.creativeVsAnalytical?.toDouble() ?? 3.0;
          _onboardingData.emotionalVsPractical =
              p.emotionalVsPractical?.toDouble() ?? 3.0;
          _onboardingData.communicationStyle = p.communicationStyle;
          _onboardingData.conflictStyle = p.conflictStyle;
          _onboardingData.socialEnergy = p.socialEnergy;
          _onboardingData.loveLanguages = p.loveLanguages;
          _onboardingData.personalValues = p.personalValues;
        }

        final i = profile.interestProfile;
        if (i != null) {
          _onboardingData.interests = i.interests;
          _onboardingData.favouriteInterests = i.favouriteInterests;
          _onboardingData.customInterests = i.customInterests;
        }

        final r = profile.relationshipPreferences;
        if (r != null) {
          _onboardingData.relationshipIntention = r.relationshipIntention;
          _onboardingData.preferredAgeMin = r.preferredAgeMin;
          _onboardingData.preferredAgeMax = r.preferredAgeMax;
          _onboardingData.preferredDistanceKm = r.preferredDistanceKm;
          _onboardingData.preferredGenders = r.preferredGenders;
          _onboardingData.relationshipPace = r.relationshipPace;
          _onboardingData.communicationPreference = r.communicationPreference;
          _onboardingData.idealFirstDate = r.idealFirstDate;
          _onboardingData.relationshipValues = r.relationshipValues;
          _onboardingData.partnerQualities = r.partnerQualities;
          _onboardingData.dealBreakers = r.dealBreakers;
          _onboardingData.futureGoals = r.futureGoals;
        }

        if (profile.media.isNotEmpty) {
          _onboardingData.photos = profile.media
              .map((m) => m.storageReference)
              .toList();
          _onboardingData.photoCaptions = profile.media
              .map((m) => m.caption ?? '')
              .toList();
          final pIdx = profile.media.indexWhere((m) => m.isPrimary);
          _onboardingData.primaryPhotoIndex = pIdx >= 0 ? pIdx : 0;
        }

        if (profile.prompts.isNotEmpty) {
          _onboardingData.prompts = {
            for (var pr in profile.prompts) pr.promptId: pr.answer,
          };
        }
      }

      // Resume from last saved step if incomplete and not initial step override
      if (progress != null && progress.completionStatus != 'completed') {
        final resumeStep = (progress.currentStep - 1).clamp(0, 16);
        if (resumeStep > _currentStepIndex) {
          setState(() {
            _currentStepIndex = resumeStep;
          });
          _pageController.jumpToPage(resumeStep);
        }
      }
    } catch (e) {
      debugPrint('Onboarding progress restore warning: $e');
    } finally {
      if (mounted) setState(() {});
    }
  }

  bool _isSkipping = false;

  Future<void> _skipToMainApp() async {
    if (_isSkipping || !mounted) return;

    if (!AdultEligibility.isEligibleMember(_onboardingData.dateOfBirth)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Complete the 13+ age check before entering VYOM.'),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Finish setup later?'),
        content: const Text(
          'You can skip the remaining details and enter VYOM now. '
          'You can add your photos, bio, interests, and preferences anytime from Profile → Edit Profile.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Continue Setup'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Skip & Enter App'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isSkipping = true);

    try {
      final userId = ProfileService.instance.currentUserId;
      final displayName = (_onboardingData.displayName ?? '').trim();
      final profession = (_onboardingData.profession ?? '').trim();
      await DatabaseService.instance.verifyAgeEligibility(
        dateOfBirth: _onboardingData.dateOfBirth!,
        parentGuardianEmail: _onboardingData.parentGuardianEmail,
      );
      if (AdultEligibility.isTeen(_onboardingData.dateOfBirth)) {
        _onboardingData.datingEnabled = false;
      }

      final userProfile = UserProfile(
        userId: userId,
        displayName: displayName.isNotEmpty ? displayName : null,
        dateOfBirthPrivate: _onboardingData.dateOfBirth,
        gender: _onboardingData.gender,
        pronouns: _onboardingData.pronouns,
        city: _onboardingData.city,
        state: _onboardingData.state,
        country: _onboardingData.country,
        hometown: _onboardingData.hometown,
        languages: _onboardingData.languages,
        profession: profession.isNotEmpty ? profession : null,
        bio: _onboardingData.bio ?? _onboardingData.shortBio,
        shortBio: _onboardingData.shortBio,
      );
      final profileSaved = await ProfileService.instance.saveUserProfile(
        userProfile,
      );
      if (!profileSaved) {
        throw StateError('Could not securely save your age eligibility.');
      }

      final publicProfileSaved = await DatabaseService.instance
          .updateUserProfile(
            fullName: displayName.isNotEmpty ? displayName : 'VYOM Member',
            age: _onboardingData.age!,
            profession: profession.isNotEmpty ? profession : 'Member',
            location: _onboardingData.city ?? '',
            bio: _onboardingData.bio ?? _onboardingData.shortBio ?? '',
          );
      if (!publicProfileSaved) {
        throw StateError('Could not verify the profile with VYOM.');
      }

      final profileSubmitted = await ProfileService.instance.submitProfile(
        userId,
      );
      if (!profileSubmitted) {
        throw StateError('Could not complete the profile setup.');
      }

      if (!mounted) return;
      await LocationService.instance.captureAfterAuthentication(context);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Welcome to VYOM! You can complete your profile anytime in Edit Profile.',
          ),
        ),
      );
      Navigator.of(context)
          .pushNamedAndRemoveUntil(RouteNames.mainShell, (route) => false);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Could not skip right now: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSkipping = false);
      }
    }
  }

  void _nextStep() {
    if (_currentStepIndex < 16) {
      final next = _currentStepIndex + 1;
      setState(() => _currentStepIndex = next);
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      // Auto-save progress
      ProfileService.instance.updateOnboardingStep(
        step: next + 1,
        completedSteps: [next],
        status: 'in_progress',
      );
    }
  }

  void _previousStep() {
    if (_currentStepIndex > 0) {
      final prev = _currentStepIndex - 1;
      setState(() => _currentStepIndex = prev);
      _pageController.animateToPage(
        prev,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _showExitDialog();
    }
  }

  void _jumpToStep(int stepNumber) {
    // stepNumber is 1-indexed (1 to 17)
    final target = (stepNumber - 1).clamp(0, 16);
    setState(() => _currentStepIndex = target);
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
  }

  Future<bool> _showExitDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Progress & Leave?'),
        content: const Text(
          'Your progress has been saved. You can return and complete your profile at any time.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop(true);
              Navigator.of(
                context,
              ).pushNamedAndRemoveUntil(RouteNames.welcome, (route) => false);
            },
            child: const Text('Save & Exit'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.initialStep <= 1) {
      return QuickSignupSetupScreen(
        initialDisplayName: _onboardingData.displayName,
        initialUsername: _onboardingData.username,
        initialDob: _onboardingData.dateOfBirth,
        initialGender: _onboardingData.gender,
        initialAvatarUrl: _onboardingData.photos.isNotEmpty
            ? _onboardingData.photos.first
            : null,
        initialRelationshipIntention: _onboardingData.relationshipIntention,
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          if (_currentStepIndex > 0) {
            _previousStep();
          } else {
            _showExitDialog();
          }
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: OnboardingSkipScope(
          onSkipToApp: _isSkipping ? null : _skipToMainApp,
          child: Stack(
            children: [
              PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(), // Prevent accidental swipes
                children: [
                  Step01AccountSetupScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                  ),
                  Step02AgeEligibilityScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step03PersonalInfoScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step04AboutMeScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step05PersonalityScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step06InterestsScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step07LifestyleScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step08RelationshipPrefsScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step09SocialDiscoveryScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step10PhysicalProfileScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step11PhotosScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step12MediaIntroScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step13PromptsScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step14PrivacyScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step15ConsentScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                  ),
                  Step16PreviewScreen(
                    data: _onboardingData,
                    onNext: _nextStep,
                    onBack: _previousStep,
                    onEditStep: (stepNumber) => _jumpToStep(stepNumber),
                  ),
                  Step17ReviewSubmitScreen(
                    data: _onboardingData,
                    onBack: _previousStep,
                    onJumpToStep: (stepNumber) => _jumpToStep(stepNumber),
                  ),
                ],
              ),
              if (_isSkipping)
                Container(
                  color: Colors.black45,
                  child: const Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
