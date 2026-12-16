import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/storage_media_service.dart';

void main() {
  group('Batch C Social Features', () {
    test('StorageMediaService accepts private chat-media references', () {
      final service = StorageMediaService.forTesting(
        (_) async => {'url': 'https://example.com/media'},
      );
      expect(
        service.isProtectedReference(
          'vyom-private://chat-media/chat/conv1/user1/clip.mp4',
        ),
        isTrue,
      );
    });

    test('Batch C SQL migration defines stories, community_messages, and chat-media bucket', () {
      final sql = File(
        'supabase/migrations/202612071003_batch_c_social_features.sql',
      ).readAsStringSync();
      expect(sql.contains('CREATE TABLE IF NOT EXISTS public.stories'), isTrue);
      expect(sql.contains('expires_at > pg_catalog.now()'), isTrue);
      expect(
        sql.contains('CREATE TABLE IF NOT EXISTS public.community_messages'),
        isTrue,
      );
      expect(sql.contains("'chat-media'"), isTrue);
    });
  });
}
