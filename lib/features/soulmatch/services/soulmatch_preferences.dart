import 'package:shared_preferences/shared_preferences.dart';

import '../../../models/profile_model.dart';

class SoulMatchPreferences {
  const SoulMatchPreferences({
    this.minimumScore = 0,
    this.verifiedOnly = false,
  });

  static const _minimumScoreKey = 'soulmatch_minimum_score_v1';
  static const _verifiedOnlyKey = 'soulmatch_verified_only_v1';

  final double minimumScore;
  final bool verifiedOnly;

  static Future<SoulMatchPreferences> load() async {
    final preferences = await SharedPreferences.getInstance();
    return SoulMatchPreferences(
      minimumScore: preferences.getDouble(_minimumScoreKey) ?? 0,
      verifiedOnly: preferences.getBool(_verifiedOnlyKey) ?? false,
    );
  }

  Future<void> save() async {
    final preferences = await SharedPreferences.getInstance();
    final scoreSaved = await preferences.setDouble(
      _minimumScoreKey,
      minimumScore,
    );
    final verifiedSaved = await preferences.setBool(
      _verifiedOnlyKey,
      verifiedOnly,
    );
    if (!scoreSaved || !verifiedSaved) {
      throw StateError('SoulMatch preferences could not be saved.');
    }
  }

  List<ProfileModel> filter(List<ProfileModel> profiles) {
    return profiles.where((profile) {
      final score = profile.hasPersonalizedMatch
          ? profile.compatibilityMatch
          : 0.0;
      final meetsScore = score == 0 ? minimumScore == 0 : score >= minimumScore;
      return meetsScore && (!verifiedOnly || profile.isVerified);
    }).toList();
  }

  static int scorePercent(ProfileModel profile) {
    final score = profile.hasPersonalizedMatch
        ? profile.compatibilityMatch
        : 0.0;
    return score.clamp(0, 100).round();
  }
}
