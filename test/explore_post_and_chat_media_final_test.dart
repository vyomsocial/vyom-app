import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/database_service.dart';
import 'package:vyom/features/chat/screens/individual_chat_screen.dart';

void main() {
  final databaseSource = File('lib/core/services/database_service.dart');
  final chatSource = File(
    'lib/features/chat/screens/individual_chat_screen.dart',
  );
  final mediaMigration = File(
    'supabase/migrations/20261211100000_r2_media_assets.sql',
  );

  test('public and Circle posts write explicit visibility semantics', () {
    expect(DatabaseService.instance, isNotNull);
    final source = databaseSource.readAsStringSync().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    expect(
      source,
      contains("'visibility': communityId == null ? 'public' : 'circle'"),
    );
    expect(source, contains("'media_url': mediaUrl"));
    expect(source, contains("'media_object_key': mediaUrl"));
    expect(source, contains("'community_id': ?communityId"));
  });

  test(
    'chat attachments use R2 refs and message-scoped read authorization',
    () {
      expect(IndividualChatScreen, isNotNull);
      final source = chatSource.readAsStringSync();
      final migration = mediaMigration.readAsStringSync();
      expect(source, contains("FileType.custom"));
      expect(source, contains("allowedExtensions: const ['pdf']"));
      expect(source, contains("purpose: 'chat_attachment'"));
      expect(
        source,
        contains(r"final reference = 'r2://$myId/$clientMessageId';"),
      );
      expect(source, contains("'[DOCUMENT]'"));
      expect(migration, contains("WHEN 'chat_attachment' THEN"));
      expect(
        migration,
        contains('pg_catalog.strpos(m.content, v_reference) > 0'),
      );
      expect(migration, contains('public.vyom_can_message_user_v1'));
    },
  );
}
