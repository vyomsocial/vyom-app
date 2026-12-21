import 'dart:math';

import '../../../models/profile_model.dart';

class DiscoveryProfileRotation {
  const DiscoveryProfileRotation._();

  static const Duration _recentSignupWindow = Duration(hours: 72);

  static List<ProfileModel> prepare(
    Iterable<ProfileModel> profiles, {
    String? previousFirstId,
    Random? random,
    DateTime? now,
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

    final cutoff = (now ?? DateTime.now()).toUtc().subtract(
      _recentSignupWindow,
    );
    final recentSignups = <ProfileModel>[];
    final olderProfiles = <ProfileModel>[];

    for (final profile in uniqueProfiles) {
      final created = profile.createdAt?.toUtc();
      if (created != null && created.isAfter(cutoff)) {
        recentSignups.add(profile);
      } else {
        olderProfiles.add(profile);
      }
    }

    recentSignups.sort((a, b) => b.createdAt!.compareTo(a.createdAt!));

    olderProfiles.shuffle(random ?? Random());
    if (recentSignups.isEmpty &&
        olderProfiles.length > 1 &&
        olderProfiles.first.id == previousFirstId) {
      final nextDifferentProfile = olderProfiles.indexWhere(
        (profile) => profile.id != previousFirstId,
        1,
      );
      if (nextDifferentProfile > 0) {
        final firstBatch = olderProfiles.sublist(0, nextDifferentProfile);
        olderProfiles
          ..removeRange(0, nextDifferentProfile)
          ..addAll(firstBatch);
      }
    }
    return <ProfileModel>[...recentSignups, ...olderProfiles];
  }
}
