import 'package:supabase_flutter/supabase_flutter.dart';

/// Repository encapsulating 24-hour user stories persistence in Supabase.
class StoriesRepository {
  StoriesRepository._();
  static final StoriesRepository instance = StoriesRepository._();

  Future<List<Map<String, dynamic>>> fetchActiveStories({
    int limit = 20,
  }) async {
    try {
      final rows = await Supabase.instance.client
          .from('stories')
          .select(
            'id, user_id, media_url, media_type, caption, created_at, expires_at, profiles(first_name, avatar_url)',
          )
          .gt('expires_at', DateTime.now().toUtc().toIso8601String())
          .order('created_at', ascending: false)
          .limit(limit);
      return List<Map<String, dynamic>>.from(rows as List);
    } catch (_) {
      return const [];
    }
  }

  Future<void> createStory({
    required String userId,
    required String mediaUrl,
    String mediaType = 'image',
    String caption = '',
  }) async {
    await Supabase.instance.client.from('stories').insert({
      'user_id': userId,
      'media_url': mediaUrl,
      'media_type': mediaType,
      'caption': caption,
    });
  }

  Future<void> deleteStory(String storyId) async {
    await Supabase.instance.client.from('stories').delete().eq('id', storyId);
  }
}
