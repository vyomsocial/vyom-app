import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/database_service.dart';

void main() {
  test('buildPublicProfileUpdatePayload omits server-managed profile_field_sources', () {
    final payload = DatabaseService.buildPublicProfileUpdatePayload(
      email: 'user@vyom.test',
      fullName: 'Aarav Sharma',
      username: '@aarav',
      age: 26,
      profession: 'Designer',
      location: 'Mumbai',
      bio: 'Hello VYOM',
      avatarUrl: 'r2://11111111-1111-4111-8111-111111111111',
      isPrivate: true,
    );

    expect(payload.containsKey('profile_field_sources'), isFalse);
    expect(payload['username'], 'aarav');
    expect(payload['first_name'], 'Aarav');
    expect(payload['is_private'], isTrue);
    expect(payload['avatar_urls'], [
      'r2://11111111-1111-4111-8111-111111111111',
    ]);
  });
}
