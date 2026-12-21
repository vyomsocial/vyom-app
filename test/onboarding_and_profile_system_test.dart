import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyom/core/utils/profile_completion.dart';
import 'package:vyom/features/onboarding/data/onboarding_data.dart';
import 'package:vyom/models/complete_user_profile_model.dart';
import 'package:vyom/models/consent_record_model.dart';
import 'package:vyom/models/interest_profile_model.dart';
import 'package:vyom/models/onboarding_progress_model.dart';
import 'package:vyom/models/personality_profile_model.dart';
import 'package:vyom/models/profile_media_model.dart';
import 'package:vyom/models/profile_prompt_model.dart';
import 'package:vyom/models/profile_visibility_model.dart';
import 'package:vyom/models/social_preferences_model.dart';
import 'package:vyom/models/user_account_model.dart';
import 'package:vyom/models/user_profile_model.dart';
import 'package:vyom/repositories/local_profile_repository.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('1. Age Eligibility & DOB Protection', () {
    test('Visible profile DTO keeps private DOB and match filters out', () {
      final profile = CompleteUserProfile.fromVisibleJson({
        'user_profile': {
          'user_id': 'visible-user',
          'display_name': 'Visible User',
          'gender': null,
          'date_of_birth_private': '1990-01-01T00:00:00Z',
          'instagram_id': 'private-handle',
        },
        'relationship_preferences': {
          'user_id': 'visible-user',
          'relationship_intention': 'long-term',
          'preferred_age_min': 24,
          'preferred_age_max': 30,
          'preferred_distance_km': 12,
          'preferred_genders': ['private-value'],
          'relationship_values': ['trust'],
          'deal_breakers': ['private-value'],
        },
        'visibility': {
          'user_id': 'visible-user',
          'can_view_photos': false,
          'age_visible': false,
          'gender_visible': 'hidden',
          'interests_visible': 'connections',
          'lifestyle_visible': 'hidden',
        },
        'prompts': [
          {
            'id': 'prompt-1',
            'user_id': 'visible-user',
            'prompt_id': 1,
            'prompt_text': 'A perfect day',
            'answer': 'A quiet hike',
          },
        ],
      });

      expect(profile.userProfile?.dateOfBirthPrivate, isNull);
      expect(profile.userProfile?.instagramId, isNull);
      expect(
        profile.relationshipPreferences?.relationshipIntention,
        'long-term',
      );
      expect(profile.relationshipPreferences?.preferredAgeMin, 18);
      expect(profile.relationshipPreferences?.preferredAgeMax, 45);
      expect(profile.relationshipPreferences?.preferredDistanceKm, 50);
      expect(profile.relationshipPreferences?.preferredGenders, isEmpty);
      expect(profile.relationshipPreferences?.dealBreakers, isEmpty);
      expect(profile.visibility?.ageVisible, isFalse);
      expect(profile.visibility?.canViewPhotos, isFalse);
      expect(profile.visibility?.genderVisible, 'hidden');
      expect(profile.prompts.single.answer, 'A quiet hike');
    });

    test('Calculates age accurately from dateOfBirthPrivate without exposing raw DOB', () {
      final now = DateTime.now();
      final exactly25YearsAgo = DateTime(now.year - 25, now.month, now.day);
      final profile = UserProfile(
        userId: 'test_u1',
        displayName: 'Elena Vance',
        dateOfBirthPrivate: exactly25YearsAgo,
      );

      expect(profile.age, equals(25));
      expect(profile.age! >= 18, isTrue);
    });

    test('Identifies underage date of birth (< 18 years old)', () {
      final now = DateTime.now();
      final sixteenYearsAgo = DateTime(now.year - 16, now.month, now.day);
      final profile = UserProfile(
        userId: 'test_u2',
        displayName: 'Underage User',
        dateOfBirthPrivate: sixteenYearsAgo,
      );

      expect(profile.age, equals(16));
      expect(profile.age! >= 18, isFalse);
    });

    test(
      'Computed age handles birthday not yet occurred this calendar year',
      () {
        final now = DateTime.now();
        // Birthday in future month of the year
        final birthDate = DateTime(now.year - 20, 12, 31);
        final profile = UserProfile(
          userId: 'test_u3',
          dateOfBirthPrivate: birthDate,
        );

        if (now.month < 12 || (now.month == 12 && now.day < 31)) {
          expect(profile.age, equals(19));
        } else {
          expect(profile.age, equals(20));
        }
      },
    );
  });

  group('2. User Account & Security Rules', () {
    test(
      'UserAccount model preserves non-plaintext authentication integrity',
      () {
        final account = UserAccount(
          id: 'acc_123',
          email: 'maya.lin@vyom.app',
          phone: '+447911123456',
          username: 'mayalin_arch',
          authProvider: 'email',
          accountStatus: 'active',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 2),
        );

        final json = account.toJson();
        expect(json.containsKey('password'), isFalse);
        expect(json.containsKey('plaintext_password'), isFalse);
        expect(json['username'], equals('mayalin_arch'));

        final reconstructed = UserAccount.fromJson(json);
        expect(reconstructed.id, equals(account.id));
        expect(reconstructed.username, equals(account.username));
      },
    );
  });

  test('Social discovery modes are opt-in when no saved preference exists', () {
    const defaults = SocialPreferences(userId: 'test_user');
    final loaded = SocialPreferences.fromJson({'user_id': 'test_user'});

    expect(defaults.friendshipEnabled, isFalse);
    expect(defaults.datingEnabled, isFalse);
    expect(loaded.friendshipEnabled, isFalse);
    expect(loaded.datingEnabled, isFalse);
  });

  group('3. Onboarding Data & Step Progress Tracking', () {
    test(
      'OnboardingData tracks multi-step state and completion accurately',
      () {
        final data = OnboardingData();

        expect(data.overallCompletion(), equals(0.0));
        expect(data.isStepComplete(1), isFalse);

        // Step 1: Account
        data.setStepData(1, {
          'fullName': 'Maya Lin',
          'displayName': 'Maya',
          'email': 'maya@test.com',
          'username': 'maya_design',
          'consentTerms': true,
          'consentPrivacy': true,
        });

        expect(data.displayName, equals('Maya'));
        expect(data.isStepComplete(1), isTrue);

        // Step 2: Age
        data.setStepData(2, {'dateOfBirth': DateTime(1999, 4, 15)});
        expect(data.age, isNotNull);
        expect(data.age! >= 18, isTrue);

        // Step 6: Interests & Custom interest
        data.setStepData(6, {
          'interests': ['Acoustic Jazz', 'Indie Vinyl', 'Contemporary Art'],
          'favouriteInterests': ['Acoustic Jazz'],
          'customInterests': ['Custom Japanese Woodworking'],
        });
        expect(data.interests.length, equals(3));
        expect(data.customInterests, contains('Custom Japanese Woodworking'));

        expect(data.overallCompletion(), greaterThan(0.0));
      },
    );

    test('OnboardingData permits optional field skipping without penalty', () {
      final data = OnboardingData();
      // Step 7: Lifestyle skipped
      data.setStepData(7, {
        'smokingPreference': null,
        'alcoholPreference': null,
        'routineType': null,
      });

      expect(data.isStepComplete(7), isTrue);
      expect(data.smokingPreference, isNull);
    });
  });

  group('4. Profile Completion Engine', () {
    test('Calculates score based only on non-sensitive meaningful fields', () {
      const fullProfile = CompleteUserProfile(
        userProfile: UserProfile(
          userId: 'u_complete',
          displayName: 'Maya Lin',
          dateOfBirthPrivate: null, // Test without DOB
          gender: 'Woman',
          city: 'London',
          profession: 'Architect',
          headline: 'Spatial Designer',
          bio: 'Long detailed bio about spatial design and brutalist architecture in the heart of London.',
        ),
        interestProfile: InterestProfile(
          userId: 'u_complete',
          interests: [
            'Architecture',
            'Jazz',
            'Coffee',
            'Design',
            'Photography',
          ],
        ),
        personalityProfile: PersonalityProfile(
          userId: 'u_complete',
          energyType: 'Ambivert',
          personalValues: ['Authenticity', 'Curiosity'],
        ),
        media: [
          ProfileMedia(
            id: 'm1',
            userId: 'u_complete',
            mediaType: 'photo',
            storageReference: 'assets/images/maya.jpg',
            isPrimary: true,
          ),
          ProfileMedia(
            id: 'm2',
            userId: 'u_complete',
            mediaType: 'photo',
            storageReference: 'assets/images/maya2.jpg',
          ),
        ],
        prompts: [
          ProfilePrompt(
            id: 'p1',
            userId: 'u_complete',
            promptId: 1,
            promptText: 'Sunday',
            answer: 'Vinyl and espresso',
          ),
          ProfilePrompt(
            id: 'p2',
            userId: 'u_complete',
            promptId: 2,
            promptText: 'Talk for hours',
            answer: 'Brutalist structures',
          ),
        ],
      );

      final score = ProfileCompletionEngine.calculate(fullProfile);
      expect(score, greaterThanOrEqualTo(0.7)); // Substantial completion
    });

    test('Recommends actionable items when core fields are missing', () {
      const emptyProfile = CompleteUserProfile();
      final recommendations = ProfileCompletionEngine.getRecommendations(
        emptyProfile,
      );

      expect(recommendations.isNotEmpty, isTrue);
      final titles = recommendations.map((r) => r.title).toList();
      expect(titles, contains('Add a Profile Photo'));
      expect(titles, contains('Write a Bio'));
      expect(titles, contains('Select at least 3 Interests'));
    });
  });

  group('5. LocalProfileRepository Persistence & Synchronization', () {
    late LocalProfileRepository repo;

    setUp(() {
      repo = LocalProfileRepository();
    });

    test('Saves and restores UserProfile accurately', () async {
      const user = UserProfile(
        userId: 'persisted_user_1',
        displayName: 'Julian Carter',
        city: 'Milan',
        country: 'Italy',
        profession: 'Industrial Designer',
        bio: 'Designing audio amplifiers and timeless furniture.',
        languages: ['English', 'Italian'],
      );

      final saved = await repo.saveUserProfile(user);
      expect(saved, isTrue);

      final retrieved = await repo.getUserProfile('persisted_user_1');
      expect(retrieved, isNotNull);
      expect(retrieved!.displayName, equals('Julian Carter'));
      expect(retrieved.city, equals('Milan'));
      expect(retrieved.languages, contains('Italian'));
    });

    test(
      'Saves and restores Interests with Custom and Favourite tags',
      () async {
        const interests = InterestProfile(
          userId: 'persisted_user_1',
          interests: ['Vinyl', 'Coffee', 'Trekking'],
          favouriteInterests: ['Vinyl'],
          customInterests: ['Analog Synthesizers'],
        );

        await repo.saveInterestProfile(interests);
        final retrieved = await repo.getInterestProfile('persisted_user_1');

        expect(retrieved, isNotNull);
        expect(retrieved!.favouriteInterests, contains('Vinyl'));
        expect(retrieved.customInterests, contains('Analog Synthesizers'));
      },
    );

    test('Persists and tracks OnboardingProgress resume state', () async {
      final progress = OnboardingProgress(
        userId: 'persisted_user_1',
        currentStep: 8,
        completedSteps: [1, 2, 3, 4, 5, 6, 7, 8],
        completionStatus: 'in_progress',
        lastSavedAt: DateTime.now(),
      );

      await repo.saveOnboardingProgress(progress);
      final retrieved = await repo.getOnboardingProgress('persisted_user_1');

      expect(retrieved, isNotNull);
      expect(retrieved!.currentStep, equals(8));
      expect(retrieved.completedSteps.length, equals(8));
      expect(retrieved.completionStatus, equals('in_progress'));

      // Submit profile transition
      final submitted = await repo.submitProfile('persisted_user_1');
      expect(submitted, isTrue);

      final finalProgress = await repo.getOnboardingProgress(
        'persisted_user_1',
      );
      expect(finalProgress!.completionStatus, equals('completed'));
      expect(finalProgress.currentStep, equals(17));
    });

    test(
      'Persists ProfileVisibility settings and separates public vs private',
      () async {
        const visibility = ProfileVisibility(
          userId: 'persisted_user_1',
          profileVisibility: 'connections',
          photoVisibility: 'connections',
          ageVisible: false,
          interestsVisible: 'visible',
        );

        await repo.saveProfileVisibility(visibility);
        final retrieved = await repo.getProfileVisibility('persisted_user_1');

        expect(retrieved, isNotNull);
        expect(retrieved!.ageVisible, isFalse);
        expect(retrieved.profileVisibility, equals('connections'));
      },
    );

    test('Persists DPDP Consent Records with timestamp', () async {
      final consent = ConsentRecord(
        id: 'consent_dpdp_1',
        userId: 'persisted_user_1',
        purpose: 'terms_and_privacy',
        consentStatus: true,
        noticeVersion: '1.0',
        createdAt: DateTime.now(),
      );

      await repo.saveConsentRecord(consent);
      final records = await repo.getConsentRecords('persisted_user_1');

      expect(records.isNotEmpty, isTrue);
      expect(records.first.purpose, equals('terms_and_privacy'));
      expect(records.first.consentStatus, isTrue);
    });

    test(
      'Assembles CompleteUserProfile aggregate from all sub-entities',
      () async {
        const user = UserProfile(
          userId: 'agg_user',
          displayName: 'Elena Vance',
          city: 'London',
        );
        const interest = InterestProfile(
          userId: 'agg_user',
          interests: ['Art', 'Design'],
        );

        await repo.saveUserProfile(user);
        await repo.saveInterestProfile(interest);

        final complete = await repo.getCompleteProfile('agg_user');
        expect(complete.userProfile?.displayName, equals('Elena Vance'));
        expect(complete.interestProfile?.interests, contains('Art'));
      },
    );

    test(
      'SupabaseProfileRepository never writes date_of_birth_private directly',
      () {
        final repoSource = File(
          'lib/repositories/supabase_profile_repository.dart',
        ).readAsStringSync();
        expect(
          repoSource.contains("payload.remove('date_of_birth_private')"),
          isTrue,
        );
        expect(
          repoSource.contains("payload['date_of_birth_private'] ="),
          isFalse,
        );
      },
    );
  });
}
