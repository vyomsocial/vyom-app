import '../../models/complete_user_profile_model.dart';

class ProfileRecommendation {
  final String title;
  final String description;
  final int stepTarget;
  final String category;

  const ProfileRecommendation({
    required this.title,
    required this.description,
    required this.stepTarget,
    required this.category,
  });
}

/// Robust Profile Completion Engine that computes completion percentages
/// based on non-sensitive, meaningful profile inputs without penalizing users
/// for opting out of private/sensitive disclosures.
class ProfileCompletionEngine {
  /// Calculate profile completion score (0.0 to 1.0)
  static double calculate(CompleteUserProfile? profile) {
    if (profile == null) return 0.0;
    int earnedPoints = 0;
    const int totalPossiblePoints = 100;

    final user = profile.userProfile;
    // 1. Account & Age (20 pts)
    if (user != null &&
        user.displayName != null &&
        user.displayName!.trim().isNotEmpty) {
      earnedPoints += 10;
    }
    if (user != null && user.age != null && user.age! >= 18) {
      earnedPoints += 10;
    }

    // 2. Basic Information (15 pts)
    if (user != null) {
      if (user.gender != null && user.gender!.isNotEmpty) {
        earnedPoints += 4;
      }
      if (user.city != null && user.city!.isNotEmpty) {
        earnedPoints += 4;
      }
      if (user.profession != null && user.profession!.isNotEmpty) {
        earnedPoints += 4;
      }
      if (user.headline != null && user.headline!.isNotEmpty) {
        earnedPoints += 3;
      }
    }

    // 3. About Me & Bio (15 pts)
    if (user != null) {
      if (user.bio != null && user.bio!.trim().length >= 20) {
        earnedPoints += 10;
      } else if (user.shortBio != null && user.shortBio!.trim().isNotEmpty) {
        earnedPoints += 6;
      }
      if (user.personalIntro != null && user.personalIntro!.trim().isNotEmpty) {
        earnedPoints += 5;
      }
    }

    // 4. Photos (15 pts)
    if (profile.media.isNotEmpty) {
      final hasPrimary = profile.media.any((m) => m.isPrimary);
      earnedPoints += hasPrimary ? 10 : 8;
      if (profile.media.length >= 2) {
        earnedPoints += 5;
      }
    }

    // 5. Interests (15 pts)
    if (profile.interestProfile != null) {
      final count = profile.interestProfile!.interests.length;
      if (count >= 5) {
        earnedPoints += 15;
      } else if (count >= 3) {
        earnedPoints += 10;
      } else if (count > 0) {
        earnedPoints += 5;
      }
    }

    // 6. Personality (10 pts)
    if (profile.personalityProfile != null) {
      if (profile.personalityProfile!.energyType != null) earnedPoints += 5;
      if (profile.personalityProfile!.personalValues.isNotEmpty) {
        earnedPoints += 5;
      }
    }

    // 7. Prompts (10 pts)
    if (profile.prompts.isNotEmpty) {
      final answered = profile.prompts
          .where((p) => p.answer.trim().isNotEmpty)
          .length;
      if (answered >= 2) {
        earnedPoints += 10;
      } else if (answered == 1) {
        earnedPoints += 5;
      }
    }

    return (earnedPoints / totalPossiblePoints).clamp(0.0, 1.0);
  }

  /// Honest, friendly milestone guidance based on completion percentage.
  static String milestoneMessage(double score) {
    final pct = (score * 100).round();
    if (pct >= 100) {
      return 'Your profile is complete! You\'re ready to get the most out of VYOM.';
    }
    if (pct >= 85) {
      return 'Almost complete! Answer a few more questions to improve your matching experience.';
    }
    if (pct >= 70) {
      return 'You\'re getting there! A few more details can help us understand your preferences.';
    }
    if (pct >= 50) {
      return 'Great start! Tell us about your interests and personality.';
    }
    if (pct >= 35) {
      return 'Your profile is ready! Add more details to help people know you better.';
    }
    return 'Add a few basic details so VYOM can show you relevant people.';
  }

  static List<String> completedSections(CompleteUserProfile? profile) {
    if (profile == null) return const [];
    final out = <String>[];
    final u = profile.userProfile;
    if (u?.displayName?.trim().isNotEmpty == true && (u?.age ?? 0) >= 18) {
      out.add('Basic Details');
    }
    if (profile.media.isNotEmpty) out.add('Profile Photo');
    if (profile.relationshipPreferences?.relationshipIntention
            ?.trim()
            .isNotEmpty ==
        true) {
      out.add('Relationship Goal');
    }
    if (u?.bio?.trim().isNotEmpty == true ||
        u?.shortBio?.trim().isNotEmpty == true) {
      out.add('About You');
    }
    if ((profile.interestProfile?.interests.length ?? 0) >= 3) {
      out.add('Interests');
    }
    if (profile.personalityProfile?.energyType != null) {
      out.add('Personality');
    }
    if (profile.prompts.any((p) => p.answer.trim().isNotEmpty)) {
      out.add('Prompts');
    }
    return out;
  }

  static List<String> remainingSections(CompleteUserProfile? profile) {
    final done = completedSections(profile).toSet();
    const all = [
      'Basic Details',
      'Profile Photo',
      'Relationship Goal',
      'About You',
      'Interests',
      'Personality',
      'Prompts',
    ];
    return all.where((s) => !done.contains(s)).toList(growable: false);
  }

  /// Get actionable recommendations to improve profile quality
  static List<ProfileRecommendation> getRecommendations(
    CompleteUserProfile? profile,
  ) {
    final list = <ProfileRecommendation>[];
    if (profile == null) {
      list.add(
        const ProfileRecommendation(
          title: 'Start Onboarding',
          description: 'Complete your initial profile setup to get discovered.',
          stepTarget: 1,
          category: 'Getting Started',
        ),
      );
      return list;
    }

    final user = profile.userProfile;

    if (profile.media.isEmpty) {
      list.add(
        const ProfileRecommendation(
          title: 'Add a Profile Photo',
          description: 'Profiles with real portraits receive significantly more meaningful connections.',
          stepTarget: 11,
          category: 'Media',
        ),
      );
    }

    if (user?.bio == null || user!.bio!.trim().length < 20) {
      list.add(
        const ProfileRecommendation(
          title: 'Write a Bio',
          description:
              'Tell people about yourself and what drives your curiosity.',
          stepTarget: 4,
          category: 'About',
        ),
      );
    }

    final interestCount = profile.interestProfile?.interests.length ?? 0;
    if (interestCount < 3) {
      list.add(
        const ProfileRecommendation(
          title: 'Select at least 3 Interests',
          description: 'Shared passions help the discovery algorithm suggest compatible connections.',
          stepTarget: 6,
          category: 'Interests',
        ),
      );
    }

    if (profile.prompts.where((p) => p.answer.trim().isNotEmpty).length < 2) {
      list.add(
        const ProfileRecommendation(
          title: 'Answer 2 Profile Prompts',
          description:
              'Prompts provide great conversation starters for new matches.',
          stepTarget: 13,
          category: 'Prompts',
        ),
      );
    }

    if (profile.personalityProfile?.energyType == null) {
      list.add(
        const ProfileRecommendation(
          title: 'Set Personality Traits',
          description: 'Clarify your social energy and communication style.',
          stepTarget: 5,
          category: 'Personality',
        ),
      );
    }

    return list;
  }
}
