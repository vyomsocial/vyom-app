import 'dart:math';

import '../../../models/profile_model.dart';

class DiscoveryProfileRotation {
  const DiscoveryProfileRotation._();

  static List<ProfileModel> prepare(
    Iterable<ProfileModel> profiles, {
    String? previousFirstId,
    Random? random,
  }) {
    final uniqueProfiles = <ProfileModel>[];
    final seenProfiles = <String>{};

    for (final profile in profiles) {
      final id = profile.id.trim();
      final key = id.isNotEmpty
          ? 'id:${id.toLowerCase()}'
          : 'name:${profile.name.trim().toLowerCase()}';
      if (key == 'name:' || !seenProfiles.add(key)) continue;
      uniqueProfiles.add(profile);
    }

    uniqueProfiles.shuffle(random ?? Random());
    if (uniqueProfiles.length > 1 &&
        uniqueProfiles.first.id == previousFirstId) {
      final nextDifferentProfile = uniqueProfiles.indexWhere(
        (profile) => profile.id != previousFirstId,
        1,
      );
      if (nextDifferentProfile > 0) {
        final firstBatch = uniqueProfiles.sublist(0, nextDifferentProfile);
        uniqueProfiles
          ..removeRange(0, nextDifferentProfile)
          ..addAll(firstBatch);
      }
    }
    return uniqueProfiles;
  }
}
