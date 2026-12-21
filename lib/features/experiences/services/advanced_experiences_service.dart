import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/storage_media_service.dart';

/// Backend service for VYOM's 12 Social & Premium Experiences.
class AdvancedExperiencesService {
  AdvancedExperiencesService._();
  static final AdvancedExperiencesService instance =
      AdvancedExperiencesService._();

  SupabaseClient get _client => Supabase.instance.client;
  String? get currentUserId => _client.auth.currentUser?.id;

  // ---------------------------------------------------------------------------
  // 1. VOICE PERSONALITY PROFILE
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>?> fetchMyVoiceAsset() async {
    final uid = currentUserId;
    if (uid == null) return null;
    final row = await _client
        .from('voice_profile_assets')
        .select()
        .eq('user_id', uid)
        .maybeSingle();
    if (row == null) return null;
    final map = Map<String, dynamic>.from(row);
    final path = map['object_path']?.toString() ?? '';
    if (path.isNotEmpty) {
      if (path.startsWith('r2://') || path.startsWith('vyom-private://')) {
        map['signed_url'] = await StorageMediaService.instance
            .resolvePlaybackUrl(path);
      } else {
        map['signed_url'] = await _client.storage
            .from('voice-intros')
            .createSignedUrl(path, 3600);
      }
    }
    return map;
  }

  Future<Map<String, dynamic>> uploadVoiceIntro({
    required File file,
    required int durationSeconds,
    required String visibility,
  }) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to upload a voice intro.');
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
      throw ArgumentError('Voice file must be between 1 byte and 10 MB.');
    }
    final ext = file.path.split('.').last.toLowerCase();
    const supportedExtensions = {'m4a', 'aac', 'mp3', 'wav', 'ogg'};
    if (!supportedExtensions.contains(ext)) {
      throw ArgumentError('Use an M4A, AAC, MP3, WAV, or OGG voice file.');
    }
    final mime = switch (ext) {
      'mp3' => 'audio/mpeg',
      'aac' => 'audio/aac',
      'wav' => 'audio/wav',
      'ogg' => 'audio/ogg',
      _ => 'audio/mp4',
    };
    final previousAsset = await _client
        .from('voice_profile_assets')
        .select('object_path')
        .eq('user_id', uid)
        .maybeSingle();
    final previousReference = previousAsset?['object_path']?.toString();
    final r2Ref = await StorageMediaService.instance.uploadBinaryWithRetry(
      purpose: 'voice_intro',
      bytes: bytes,
      contentType: mime,
      idempotencyKey: const Uuid().v4(),
    );

    late final Map<String, dynamic> row;
    try {
      row = await _client
          .from('voice_profile_assets')
          .upsert({
            'user_id': uid,
            'storage_bucket': 'r2',
            'object_path': r2Ref,
            'duration_seconds': durationSeconds.clamp(1, 60),
            'format': ext,
            'file_size_bytes': bytes.length,
            'visibility': visibility,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          }, onConflict: 'user_id')
          .select()
          .single();
    } catch (_) {
      await StorageMediaService.instance.removeObjectQuietly(reference: r2Ref);
      rethrow;
    }

    if (previousReference != null &&
        previousReference != r2Ref &&
        previousReference.startsWith('r2://')) {
      await StorageMediaService.instance.removeObjectQuietly(
        reference: previousReference,
      );
    }

    final map = Map<String, dynamic>.from(row);
    map['signed_url'] = await StorageMediaService.instance.resolvePlaybackUrl(
      r2Ref,
    );
    return map;
  }

  Future<void> updateVoiceVisibility(String visibility) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _client
        .from('voice_profile_assets')
        .update({
          'visibility': visibility,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('user_id', uid);
  }

  Future<void> deleteVoiceIntro(String? objectPath) async {
    final uid = currentUserId;
    if (uid == null) return;
    if (objectPath != null && objectPath.isNotEmpty) {
      if (objectPath.startsWith('r2://')) {
        await StorageMediaService.instance.deleteObject(reference: objectPath);
      } else if (objectPath.startsWith('vyom-private://')) {
        final reference = Uri.tryParse(objectPath);
        final path = reference?.pathSegments.join('/');
        if (reference?.host != 'voice-intros' || path == null || path.isEmpty) {
          throw const R2MediaException(
            'The saved voice intro reference is invalid.',
          );
        }
        await _client.storage.from('voice-intros').remove([path]);
      } else {
        await _client.storage.from('voice-intros').remove([objectPath]);
      }
    }
    await _client.from('voice_profile_assets').delete().eq('user_id', uid);
  }

  // ---------------------------------------------------------------------------
  // 2. CHAT MINI GAMES
  // ---------------------------------------------------------------------------
  Future<List<Map<String, dynamic>>> fetchMyGameSessions() async {
    final uid = currentUserId;
    if (uid == null) return [];
    final rows = await _client
        .from('mini_game_sessions')
        .select()
        .or('inviter_id.eq.$uid,invitee_id.eq.$uid')
        .order('updated_at', ascending: false)
        .limit(30);
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> createMiniGameInvite({
    required String inviteeId,
    required String gameType,
    String? conversationId,
    int totalRounds = 3,
  }) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to start a mini game.');
    final row = await _client
        .from('mini_game_sessions')
        .insert({
          'inviter_id': uid,
          'invitee_id': inviteeId,
          'conversation_id': ?conversationId,
          'game_type': gameType,
          'status': 'pending',
          'current_turn_user_id': inviteeId,
          'current_round': 1,
          'total_rounds': totalRounds,
        })
        .select()
        .single();
    return Map<String, dynamic>.from(row);
  }

  Future<void> respondToMiniGameInvite({
    required String sessionId,
    required bool accept,
  }) async {
    await _client
        .from('mini_game_sessions')
        .update({
          'status': accept ? 'active' : 'rejected',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', sessionId);
  }

  Future<void> submitMiniGameAnswer({
    required String sessionId,
    required int roundNumber,
    required String answerText,
    required String? nextTurnUserId,
    required int totalRounds,
  }) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to submit an answer.');
    await _client.from('mini_game_answers').upsert({
      'session_id': sessionId,
      'user_id': uid,
      'round_number': roundNumber,
      'answer_text': answerText.trim(),
    }, onConflict: 'session_id,user_id,round_number');

    final answers = await _client
        .from('mini_game_answers')
        .select('user_id')
        .eq('session_id', sessionId)
        .eq('round_number', roundNumber);

    final bothAnswered = answers.length >= 2;
    final nextRound = bothAnswered ? roundNumber + 1 : roundNumber;
    final completed = bothAnswered && nextRound > totalRounds;

    await _client
        .from('mini_game_sessions')
        .update({
          'current_round': completed ? totalRounds : nextRound,
          'status': completed ? 'completed' : 'active',
          'current_turn_user_id': completed ? null : nextTurnUserId,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', sessionId);
  }

  Future<List<Map<String, dynamic>>> fetchMiniGameAnswers(
    String sessionId,
  ) async {
    final rows = await _client
        .from('mini_game_answers')
        .select()
        .eq('session_id', sessionId)
        .order('round_number');
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  // ---------------------------------------------------------------------------
  // 3. DAILY VYOM QUESTION
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>?> fetchTodayQuestion() async {
    final today = DateTime.now().toUtc().toIso8601String().split('T').first;
    var row = await _client
        .from('daily_questions')
        .select()
        .eq('question_date', today)
        .eq('is_active', true)
        .maybeSingle();
    row ??= await _client
        .from('daily_questions')
        .select()
        .eq('is_active', true)
        .order('question_date', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  Future<Map<String, dynamic>?> fetchMyDailyAnswer(String questionId) async {
    final uid = currentUserId;
    if (uid == null) return null;
    final row = await _client
        .from('daily_question_answers')
        .select()
        .eq('question_id', questionId)
        .eq('user_id', uid)
        .maybeSingle();
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  Future<void> submitDailyAnswer({
    required String questionId,
    required String selectedOption,
    required bool allowSimilarDiscovery,
  }) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to answer today\'s question.');
    await _client.from('daily_question_answers').upsert({
      'question_id': questionId,
      'user_id': uid,
      'selected_option': selectedOption,
      'allow_similar_discovery': allowSimilarDiscovery,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'question_id,user_id');
  }

  Future<List<Map<String, dynamic>>> fetchDailyStats(String questionId) async {
    final res = await _client.rpc(
      'get_daily_question_stats_v1',
      params: {'p_question_id': questionId},
    );
    return (res as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> fetchSimilarDailyUsers({
    required String questionId,
    required String selectedOption,
  }) async {
    final uid = currentUserId;
    final rows = await _client
        .from('daily_question_answers')
        .select('user_id, profiles(id, full_name, username, avatar_url)')
        .eq('question_id', questionId)
        .eq('selected_option', selectedOption)
        .eq('allow_similar_discovery', true)
        .neq('user_id', uid ?? '')
        .limit(15);
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  // ---------------------------------------------------------------------------
  // 4. SOCIAL SPEED CONNECT
  // ---------------------------------------------------------------------------
  Future<List<Map<String, dynamic>>> fetchSocialConnectSessions() async {
    final rows = await _client
        .from('social_connect_sessions')
        .select()
        .inFilter('status', ['live', 'upcoming'])
        .order('starts_at');
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> joinSocialConnectSession(String sessionId) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _client.from('social_connect_participants').upsert({
      'session_id': sessionId,
      'user_id': uid,
      'status': 'joined',
    }, onConflict: 'session_id,user_id');
  }

  Future<void> leaveSocialConnectSession(String sessionId) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _client
        .from('social_connect_participants')
        .update({'status': 'left'})
        .eq('session_id', sessionId)
        .eq('user_id', uid);
  }

  // ---------------------------------------------------------------------------
  // 5. SHARED INTEREST ROOMS
  // ---------------------------------------------------------------------------
  Future<List<Map<String, dynamic>>> fetchInterestRooms({
    String query = '',
    String? category,
  }) async {
    var req = _client.from('interest_rooms').select().eq('is_active', true);
    if (category != null && category != 'All') {
      req = req.eq('category', category);
    }
    final rows = await req.order('member_count', ascending: false);
    final list = rows.map((e) => Map<String, dynamic>.from(e)).toList();
    if (query.trim().isEmpty) return list;
    final q = query.trim().toLowerCase();
    return list.where((r) {
      final title = (r['title'] ?? '').toString().toLowerCase();
      final desc = (r['description'] ?? '').toString().toLowerCase();
      final cat = (r['category'] ?? '').toString().toLowerCase();
      return title.contains(q) || desc.contains(q) || cat.contains(q);
    }).toList();
  }

  Future<Set<String>> fetchJoinedRoomIds() async {
    final uid = currentUserId;
    if (uid == null) return {};
    final rows = await _client
        .from('interest_room_members')
        .select('room_id')
        .eq('user_id', uid);
    return rows.map((e) => e['room_id'].toString()).toSet();
  }

  Future<void> joinInterestRoom(String roomId) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to join rooms.');
    await _client.from('interest_room_members').upsert({
      'room_id': roomId,
      'user_id': uid,
      'role': 'member',
    }, onConflict: 'room_id,user_id');
  }

  Future<void> leaveInterestRoom(String roomId) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _client
        .from('interest_room_members')
        .delete()
        .eq('room_id', roomId)
        .eq('user_id', uid);
  }

  Future<List<Map<String, dynamic>>> fetchRoomMessages(String roomId) async {
    final rows = await _client
        .from('interest_room_messages')
        .select(
          'id, room_id, user_id, body, created_at, profiles(full_name, username, avatar_url)',
        )
        .eq('room_id', roomId)
        .eq('is_deleted', false)
        .order('created_at', ascending: true)
        .limit(100);
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> sendRoomMessage(String roomId, String body) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to send messages.');
    final text = body.trim();
    if (text.isEmpty || text.length > 1000) {
      throw ArgumentError('Message must be 1–1000 characters.');
    }
    await _client.from('interest_room_messages').insert({
      'room_id': roomId,
      'user_id': uid,
      'body': text,
    });
  }

  // ---------------------------------------------------------------------------
  // 6. VYOM WRAPPED
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> fetchVyomWrapped({
    String period = 'month',
  }) async {
    final res = await _client.rpc(
      'get_vyom_wrapped_v1',
      params: {'p_period': period},
    );
    return Map<String, dynamic>.from(res as Map);
  }

  // ---------------------------------------------------------------------------
  // 7. PRIVATE DISCOVERY MODE
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> fetchDiscoveryPreferences() async {
    final uid = currentUserId;
    if (uid == null) return {};
    final row = await _client
        .from('discovery_preferences')
        .select()
        .eq('user_id', uid)
        .maybeSingle();
    return row == null
        ? {
            'private_discovery_enabled': false,
            'discoverable_by': 'everyone',
            'show_in_travel_discovery': false,
            'show_age': true,
            'show_city': true,
            'allow_voice_on_public': true,
          }
        : Map<String, dynamic>.from(row);
  }

  Future<void> saveDiscoveryPreferences(Map<String, dynamic> prefs) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to save preferences.');
    await _client.from('discovery_preferences').upsert({
      'user_id': uid,
      ...prefs,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }

  // ---------------------------------------------------------------------------
  // 8. PROFILE INSIGHTS
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> fetchProfileInsights() async {
    final res = await _client.rpc('get_profile_insights_v1');
    return Map<String, dynamic>.from(res as Map);
  }

  // ---------------------------------------------------------------------------
  // 9. PROFILE STUDIO
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> fetchProfileCustomization() async {
    final uid = currentUserId;
    if (uid == null) return {};
    final row = await _client
        .from('profile_customizations')
        .select()
        .eq('user_id', uid)
        .maybeSingle();
    return row == null
        ? {
            'theme_id': 'vyom_classic',
            'frame_id': 'none',
            'background_style': 'clean',
            'highlight_style': 'pill',
          }
        : Map<String, dynamic>.from(row);
  }

  Future<void> saveProfileCustomization({
    required String themeId,
    required String frameId,
    required String backgroundStyle,
    required String highlightStyle,
  }) async {
    await _client.rpc(
      'save_profile_customization_v1',
      params: {
        'p_theme_id': themeId,
        'p_frame_id': frameId,
        'p_background_style': backgroundStyle,
        'p_highlight_style': highlightStyle,
      },
    );
  }

  Future<void> resetProfileCustomization() async {
    final uid = currentUserId;
    if (uid == null) return;
    await _client.from('profile_customizations').delete().eq('user_id', uid);
  }

  // ---------------------------------------------------------------------------
  // 10. DATE CHECK-INS (SAFETY)
  // ---------------------------------------------------------------------------
  Future<void> saveDateSafetyCheckin({
    String? datePlanId,
    required String trustedContactName,
    required String trustedContactPhone,
    required String note,
  }) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to save a safety check-in.');
    await _client.from('date_checkins').insert({
      'date_plan_id': ?datePlanId,
      'user_id': uid,
      'trusted_contact_name': trustedContactName.trim(),
      'trusted_contact_phone': trustedContactPhone.trim(),
      'status': 'checked_in',
      'checkin_note': note.trim(),
      'checked_in_at': DateTime.now().toUtc().toIso8601String(),
    });
  }
}
