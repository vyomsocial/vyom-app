import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/discover/services/discovery_profile_rotation.dart';
import 'package:vyom/models/profile_model.dart';

void main() {
  test('refresh changes the first profile and removes duplicate records', () {
    final firstLoad = DiscoveryProfileRotation.prepare([
      _profile('one'),
      _profile('two'),
      _profile('three'),
      _profile('two'),
    ], random: Random(4));
    final refreshed = DiscoveryProfileRotation.prepare(
      [_profile('one'), _profile('two'), _profile('three'), _profile('two')],
      previousFirstId: firstLoad.first.id,
      random: Random(4),
    );

    expect(refreshed.map((profile) => profile.id).toSet(), {
      'one',
      'two',
      'three',
    });
    expect(refreshed, hasLength(3));
    expect(refreshed.first.id, isNot(firstLoad.first.id));
  });

  test('does not fabricate a replacement when there is one unique profile', () {
    final profiles = DiscoveryProfileRotation.prepare(
      [_profile('only'), _profile('only')],
      previousFirstId: 'only',
      random: Random(1),
    );

    expect(profiles, hasLength(1));
    expect(profiles.single.id, 'only');
  });
}

ProfileModel _profile(String id) {
  return ProfileModel(
    id: id,
    name: id,
    age: 25,
    profession: 'Member',
    location: 'Local',
    imageUrl: '',
    compatibilityMatch: 0,
    distanceMiles: 0,
    isVerified: false,
    tags: const [],
    whyYouMatch: '',
    bio: '',
    zodiac: '',
    emotionalResonance: 0,
  );
}
