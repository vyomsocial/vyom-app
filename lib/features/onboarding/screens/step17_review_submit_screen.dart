import 'package:flutter/material.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:uuid/uuid.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/adult_eligibility.dart';
import '../../../models/consent_record_model.dart';
import '../../../models/interest_profile_model.dart';
import '../../../models/lifestyle_profile_model.dart';
import '../../../models/personality_profile_model.dart';
import '../../../models/physical_profile_model.dart';
import '../../../models/profile_media_model.dart';
import '../../../models/profile_prompt_model.dart';
import '../../../models/profile_visibility_model.dart';
import '../../../models/relationship_preferences_model.dart';
import '../../../models/social_preferences_model.dart';
import '../../../models/user_profile_model.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class Step17ReviewSubmitScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onBack;
  final void Function(int stepIndex)? onJumpToStep;

  const Step17ReviewSubmitScreen({
    super.key,
    this.data,
    this.onBack,
    this.onJumpToStep,
  });

  @override
  State<Step17ReviewSubmitScreen> createState() =>
      _Step17ReviewSubmitScreenState();
}

class _Step17ReviewSubmitScreenState extends State<Step17ReviewSubmitScreen> {
  bool _isSubmitting = false;
  String? _errorMessage;

  double _computeCompletion() {
    final d = widget.data;
    if (d == null) return 0.5;

    final isTeen = AdultEligibility.isTeen(d.dateOfBirth);
    final total = isTeen ? 9 : 10;
    int earned = 0;

    if (d.displayName?.isNotEmpty == true) earned++;
    if (d.age != null && d.age! >= AdultEligibility.minEligibleAge) earned++;
    if (d.city?.isNotEmpty == true) earned++;
    if (d.bio?.isNotEmpty == true || d.shortBio?.isNotEmpty == true) earned++;
    if (d.energyType != null) earned++;
    if (d.interests.length >= 3) earned++;
    if (d.photos.isNotEmpty) earned++;
    if (d.prompts.length >= 2) earned++;
    if (!isTeen && d.relationshipIntention != null) earned++;
    if (d.consentTerms && d.consentPrivacy) earned++;

    return earned / total;
  }

  void _requireSaved(bool saved, String section) {
    if (!saved) {
      throw StateError('Could not save $section. Please retry.');
    }
  }

  Future<void> _persistProfile({required bool markComplete}) async {
    final d = widget.data;
    if (d == null || !AdultEligibility.isEligibleMember(d.dateOfBirth)) {
      setState(() {
        _errorMessage = 'VYOM requires a verified age of at least 12.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final userId = ProfileService.instance.currentUserId;

    try {
      await DatabaseService.instance.verifyAgeEligibility(
        dateOfBirth: d.dateOfBirth!,
        parentGuardianEmail: d.parentGuardianEmail,
      );
      final isTeen = AdultEligibility.isTeen(d.dateOfBirth);
      // 1. UserProfile
      final userProfile = UserProfile(
        userId: userId,
        displayName: d?.displayName,
        dateOfBirthPrivate: d?.dateOfBirth,
        gender: d?.gender,
        pronouns: d?.pronouns,
        city: d?.city,
        state: d?.state,
        country: d?.country,
        hometown: d?.hometown,
        languages: d?.languages ?? [],
        education: d?.education,
        profession: d?.profession,
        industry: d?.industry,
        jobTitle: d?.jobTitle,
        workMode: d?.workMode,
        instagramId: d?.instagramId,
        headline: d?.headline,
        bio: d?.bio ?? d?.shortBio,
        shortBio: d?.shortBio,
        personalIntro: d?.personalIntro,
        aboutMe: d?.aboutMe,
        thingsIEnjoy: d?.thingsIEnjoy,
        personalStrengths: d?.personalStrengths,
        whatMakesHappy: d?.whatMakesHappy,
        idealWeekend: d?.idealWeekend,
        whatPeopleKnow: d?.whatPeopleKnow,
      );
      _requireSaved(
        await ProfileService.instance.saveUserProfile(userProfile),
        'your profile details',
      );

      // 2. Personality
      final personality = PersonalityProfile(
        userId: userId,
        energyType: d?.energyType,
        calmVsEnergetic: d?.calmVsEnergetic.round() ?? 3,
        spontaneousVsPlanner: d?.spontaneousVsPlanner.round() ?? 3,
        socialVsPrivate: d?.socialVsPrivate.round() ?? 3,
        creativeVsAnalytical: d?.creativeVsAnalytical.round() ?? 3,
        emotionalVsPractical: d?.emotionalVsPractical.round() ?? 3,
        communicationStyle: d?.communicationStyle,
        conflictStyle: d?.conflictStyle,
        socialEnergy: d?.socialEnergy,
        loveLanguages: d?.loveLanguages ?? [],
        personalValues: d?.personalValues ?? [],
      );
      _requireSaved(
        await ProfileService.instance.savePersonalityProfile(personality),
        'your personality details',
      );

      // 3. Interests
      final interests = InterestProfile(
        userId: userId,
        interests: d?.interests ?? [],
        favouriteInterests: d?.favouriteInterests ?? [],
        customInterests: d?.customInterests ?? [],
      );
      _requireSaved(
        await ProfileService.instance.saveInterestProfile(interests),
        'your interests',
      );

      // 4. Lifestyle
      final lifestyle = LifestyleProfile(
        userId: userId,
        routineType: d?.routineType,
        fitnessFrequency: d?.fitnessFrequency,
        foodPreferences: d?.foodPreferences ?? [],
        petPreference: d?.petPreference,
        travelFrequency: d?.travelFrequency,
        socializingFrequency: d?.socializingFrequency,
        weekendLifestyle: d?.weekendLifestyle,
        smokingPreference: d?.smokingPreference,
        alcoholPreference: d?.alcoholPreference,
        workLifeBalance: d?.workLifeBalance,
      );
      _requireSaved(
        await ProfileService.instance.saveLifestyleProfile(lifestyle),
        'your lifestyle details',
      );

      // 5. Relationship Preferences
      if (!isTeen) {
        final relPrefs = RelationshipPreferences(
          userId: userId,
          relationshipIntention: d.relationshipIntention,
          preferredAgeMin: d.preferredAgeMin,
          preferredAgeMax: d.preferredAgeMax,
          preferredDistanceKm: d.preferredDistanceKm,
          preferredGenders: d.preferredGenders,
          relationshipPace: d.relationshipPace,
          communicationPreference: d.communicationPreference,
          idealFirstDate: d.idealFirstDate,
          relationshipValues: d.relationshipValues,
          partnerQualities: d.partnerQualities,
          dealBreakers: d.dealBreakers,
          futureGoals: d.futureGoals,
        );
        _requireSaved(
          await ProfileService.instance.saveRelationshipPreferences(relPrefs),
          'your relationship preferences',
        );
      }

      // 6. Social Preferences
      final socialPrefs = SocialPreferences(
        userId: userId,
        friendshipEnabled: d?.friendshipEnabled ?? false,
        datingEnabled: !isTeen && (d?.datingEnabled ?? false),
        travelCompanionEnabled: !isTeen && (d?.travelCompanionEnabled ?? false),
        activityPartnerEnabled: !isTeen && (d?.activityPartnerEnabled ?? false),
        creativeCollabEnabled: !isTeen && (d?.creativeCollabEnabled ?? false),
        networkingEnabled: !isTeen && (d?.networkingEnabled ?? false),
        localCirclesEnabled: !isTeen && (d?.localCirclesEnabled ?? false),
        communityEnabled: isTeen || (d?.communityEnabled ?? false),
        eventParticipation: !isTeen && (d?.eventParticipation ?? false),
        sharedInterestConnections:
            !isTeen && (d?.sharedInterestConnections ?? false),
      );
      _requireSaved(
        await ProfileService.instance.saveSocialPreferences(socialPrefs),
        'your social preferences',
      );

      // 7. Physical
      final physical = PhysicalProfile(
        userId: userId,
        heightCm: d?.heightCm,
        hairColor: d?.hairColor,
        eyeColor: d?.eyeColor,
        fashionStyles: d?.fashionStyles ?? [],
        fitnessInterests: d?.fitnessInterests ?? [],
        appearanceTags: d?.appearanceTags ?? [],
      );
      _requireSaved(
        await ProfileService.instance.savePhysicalProfile(physical),
        'your physical profile',
      );

      const uuid = Uuid();

      // 8. Media
      if (d?.photos != null) {
        for (int i = 0; i < d!.photos.length; i++) {
          final caption = i < d.photoCaptions.length
              ? d.photoCaptions[i]
              : null;
          _requireSaved(
            await ProfileService.instance.saveProfileMedia(
              ProfileMedia(
                id: uuid.v5(Namespace.url.value, 'media_${userId}_$i'),
                userId: userId,
                mediaType: 'photo',
                storageReference: d.photos[i],
                caption: caption,
                sortOrder: i,
                isPrimary: i == (d.primaryPhotoIndex),
              ),
            ),
            'your photos',
          );
        }
      }

      // 9. Prompts
      if (d?.prompts != null) {
        for (final entry in d!.prompts.entries) {
          _requireSaved(
            await ProfileService.instance.saveProfilePrompt(
              ProfilePrompt(
                id: uuid.v5(
                  Namespace.url.value,
                  'prompt_${userId}_${entry.key}',
                ),
                userId: userId,
                promptId: entry.key,
                promptText: 'Prompt #${entry.key + 1}',
                answer: entry.value,
              ),
            ),
            'your profile prompts',
          );
        }
      }

      // 10. Visibility
      final visibility = ProfileVisibility(
        userId: userId,
        profileVisibility: d?.profileVisibility ?? 'connections',
        photoVisibility: d?.photoVisibility ?? 'connections',
        ageVisible: d?.ageVisible ?? true,
        genderVisible: d?.genderVisible ?? 'visible',
        pronounsVisible: d?.pronounsVisible ?? 'connections',
        interestsVisible: d?.interestsVisible ?? 'visible',
        lifestyleVisible: d?.lifestyleVisible ?? 'connections',
        onlineStatus: d?.onlineStatus ?? true,
        approximateDistance: d?.approximateDistance ?? true,
        discoverability: d?.discoverability ?? 'discoverable',
        messagePermissions: d?.messagePermissions ?? 'connections',
      );
      if (visibility.profileVisibility == 'private') {
        _requireSaved(
          await DatabaseService.instance.setProfilePrivate(true),
          'your private profile setting',
        );
      }
      _requireSaved(
        await ProfileService.instance.saveProfileVisibility(visibility),
        'your privacy settings',
      );

      // 11. Consent
      _requireSaved(
        await ProfileService.instance.saveConsentRecord(
          ConsentRecord(
            id: uuid.v5(Namespace.url.value, 'consent_terms_$userId'),
            userId: userId,
            purpose: 'terms_and_privacy',
            consentStatus: true,
            noticeVersion: '1.0',
            createdAt: DateTime.now(),
          ),
        ),
        'your consent',
      );

      if (markComplete) {
        // Sync to public.profiles so discoverable_profiles_v2 shows the new user
        final primaryPhoto = (d?.photos.isNotEmpty == true)
            ? d!.photos[d.primaryPhotoIndex.clamp(0, d.photos.length - 1)]
            : null;
        _requireSaved(
          await DatabaseService.instance.updateUserProfile(
            fullName: userProfile.displayName ?? '',
            username: d?.username,
            age: d!.age!,
            profession: userProfile.profession ?? 'Member',
            location: userProfile.city ?? '',
            bio: userProfile.bio ?? '',
            avatarUrl: primaryPhoto,
            tags: interests.interests.take(5).toList(),
            archetype: personality.energyType,
          ),
          'your discoverable profile',
        );

        // Mark complete and navigate to Discover
        _requireSaved(
          await ProfileService.instance.submitProfile(userId),
          'your onboarding completion status',
        );

        if (mounted) {
          await LocationService.instance.captureAfterAuthentication(context);
          if (!mounted) return;
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppColors.success,
              content: Text(
                'Profile successfully submitted! Welcome to VYOM Discover.',
              ),
            ),
          );
          Navigator.of(context)
              .pushNamedAndRemoveUntil(RouteNames.mainShell, (route) => false);
        }
      } else {
        // Save progress for later
        await ProfileService.instance.updateOnboardingStep(
          step: 17,
          status: 'in_progress',
        );

        if (mounted) {
          await LocationService.instance.captureAfterAuthentication(context);
          if (!mounted) return;
          setState(() {
            _isSubmitting = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Progress securely saved. You can resume anytime.'),
            ),
          );
          Navigator.of(context)
              .pushNamedAndRemoveUntil(RouteNames.mainShell, (route) => false);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = 'Persistence error: $e. You can retry safely.';
        });
      }
    }
  }

  Widget _buildCheckItem(String title, bool isComplete, int targetStep) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            isComplete
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            color: isComplete ? AppColors.success : AppColors.outline,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: isComplete
                    ? AppColors.onSurface
                    : AppColors.onSurfaceVariant,
                fontSize: 14,
                fontWeight: isComplete ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          TextButton(
            onPressed: () => widget.onJumpToStep?.call(targetStep),
            child: const Text(
              'Edit',
              style: TextStyle(fontSize: 12, color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final completion = _computeCompletion();
    final isTeen = AdultEligibility.isTeen(d?.dateOfBirth);
    final hasAccount = d?.displayName?.isNotEmpty == true;
    final hasAge = d?.age != null && d!.age! >= AdultEligibility.minEligibleAge;
    final hasBio =
        d?.bio?.isNotEmpty == true || d?.shortBio?.isNotEmpty == true;
    final hasInterests = (d?.interests.length ?? 0) >= 3;
    final hasPhotos = (d?.photos.length ?? 0) >= 1;
    final hasConsent = (d?.consentTerms == true) && (d?.consentPrivacy == true);

    return OnboardingScaffold(
      stepNumber: 17,
      title: 'Review & Final Submission',
      subtitle:
          'Your profile is ready to join the VYOM social discovery ecosystem.',
      nextLabel: 'Submit Profile & Discover',
      isLoading: _isSubmitting,
      canProceed: hasAccount && hasAge && hasConsent,
      onNext: () => _persistProfile(markComplete: true),
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(color: AppColors.onErrorContainer),
              ),
            ),
          ],

          // Completion Gauge Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.outlineVariant),
              boxShadow: AppDimensions.softShadow,
            ),
            child: Row(
              children: [
                CircularPercentIndicator(
                  radius: 40.0,
                  lineWidth: 8.0,
                  percent: completion,
                  center: Text(
                    '${(completion * 100).round()}%',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.primary,
                    ),
                  ),
                  progressColor: AppColors.primary,
                  backgroundColor: AppColors.surfaceContainer,
                  circularStrokeCap: CircularStrokeCap.round,
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Profile Completion',
                        style: AppTextStyles.titleSm(
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        completion >= 0.8
                            ? 'High aesthetic resonance! All critical core sections are complete.'
                            : 'Good foundation. Optional sections can be enriched anytime.',
                        style: AppTextStyles.bodySm(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          Text(
            'Checklist & Section Status',
            style: AppTextStyles.titleSm(color: AppColors.onSurface),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: Column(
              children: [
                _buildCheckItem('Account & Display Name *', hasAccount, 1),
                _buildCheckItem('Age Verification (12+) *', hasAge, 2),
                _buildCheckItem(
                  'Personal Details & Headline',
                  d?.headline?.isNotEmpty == true,
                  3,
                ),
                _buildCheckItem('About Me & Bio', hasBio, 4),
                _buildCheckItem(
                  'Personality Dynamic',
                  d?.energyType != null,
                  5,
                ),
                _buildCheckItem('Passions & Interests (3+)', hasInterests, 6),
                _buildCheckItem(
                  'Lifestyle Preferences',
                  d?.routineType != null,
                  7,
                ),
                _buildCheckItem(
                  isTeen
                      ? 'Dating preferences (adult-only)'
                      : 'Relationship Intention',
                  isTeen || d?.relationshipIntention != null,
                  8,
                ),
                _buildCheckItem(
                  'Social Discovery Modes',
                  d?.friendshipEnabled == true ||
                      d?.communityEnabled == true ||
                      (!isTeen && d?.datingEnabled == true),
                  9,
                ),
                _buildCheckItem('Profile Photos & Gallery', hasPhotos, 11),
                _buildCheckItem(
                  'Profile Prompts Answered',
                  (d?.prompts.length ?? 0) >= 2,
                  13,
                ),
                _buildCheckItem('Privacy & Visibility Configuration', true, 14),
                _buildCheckItem('Data Notice & DPDP Consent *', hasConsent, 15),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Save and continue later button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _isSubmitting
                  ? null
                  : () => _persistProfile(markComplete: false),
              icon: const Icon(Icons.bookmark_outline_rounded),
              label: const Text('Save and Continue Later'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
