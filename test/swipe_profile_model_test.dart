import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/swipe/models/swipe_profile.dart';

void main() {
  test(
    'keeps hidden age and location absent instead of fabricating values',
    () {
      final profile = SwipeProfile.fromJson({
        'id': 'adult-user-id',
        'name': 'A VYOM member',
        'photo_url': null,
        'age': null,
        'city': null,
        'distance_km': null,
        'interests': ['Travel'],
        'personality': const {},
      });

      expect(profile.age, isNull);
      expect(profile.city, isNull);
      expect(profile.distanceKm, isNull);
      expect(profile.interests, ['Travel']);
    },
  );

  test('rejects malformed candidate cards', () {
    expect(
      () => SwipeProfile.fromJson({'name': 'Missing ID'}),
      throwsFormatException,
    );
  });
}
