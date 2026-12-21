import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/database_service.dart';
import '../models/swipe_profile.dart';

class SwipeAccess {
  const SwipeAccess({
    required this.tier,
    required this.planActive,
    required this.trialActive,
    required this.basicSwipesFree,
    required this.datingEnabled,
    required this.profileDiscoverable,
    this.trialStartedAt,
    this.trialExpiresAt,
  });

  final String tier;
  final bool planActive;
  final bool trialActive;
  final bool basicSwipesFree;
  final bool datingEnabled;
  final bool profileDiscoverable;
  final DateTime? trialStartedAt;
  final DateTime? trialExpiresAt;

  factory SwipeAccess.fromJson(Map<String, dynamic> json) => SwipeAccess(
    tier: json['tier']?.toString() ?? 'free',
    planActive: json['plan_active'] == true,
    trialActive: json['trial_active'] == true,
    basicSwipesFree: json['basic_swipes_free'] == true,
    datingEnabled: json['dating_enabled'] == true,
    profileDiscoverable: json['profile_discoverable'] == true,
    trialStartedAt: DateTime.tryParse(
      json['trial_started_at']?.toString() ?? '',
    ),
    trialExpiresAt: DateTime.tryParse(
      json['trial_expires_at']?.toString() ?? '',
    ),
  );
}

class SwipePage {
  const SwipePage({required this.profiles, this.afterCreatedAt, this.afterId});

  final List<SwipeProfile> profiles;
  final DateTime? afterCreatedAt;
  final String? afterId;
}

class SwipeActionResult {
  const SwipeActionResult({
    required this.status,
    this.matchId,
    this.conversationId,
    this.isNewMatch = false,
  });

  final String status;
  final String? matchId;
  final String? conversationId;
  final bool isNewMatch;

  bool get accepted =>
      status == 'like' ||
      status == 'pass' ||
      status == 'duplicate' ||
      status == 'matched';
}

class SwipeMatch {
  const SwipeMatch({
    required this.id,
    required this.profile,
    required this.matchedAt,
    this.conversationId,
  });

  final String id;
  final SwipeProfile profile;
  final DateTime matchedAt;
  final String? conversationId;

  factory SwipeMatch.fromJson(Map<String, dynamic> json) {
    final profileValue = json['profile'];
    if (profileValue is! Map) {
      throw const FormatException('Swipe match is missing its profile.');
    }
    final id = json['match_id']?.toString() ?? '';
    final matchedAt = DateTime.tryParse(json['matched_at']?.toString() ?? '');
    if (id.isEmpty || matchedAt == null) {
      throw const FormatException('Swipe match response is invalid.');
    }
    return SwipeMatch(
      id: id,
      profile: SwipeProfile.fromJson(Map<String, dynamic>.from(profileValue)),
      matchedAt: matchedAt,
      conversationId: json['conversation_id']?.toString(),
    );
  }
}

class SwipeDatingService {
  SwipeDatingService({SupabaseClient? client}) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _supabase {
    final client = _client;
    if (client != null) return client;
    return Supabase.instance.client;
  }

  Future<SwipeAccess> ensureAccess() async {
    final response = await _supabase.rpc('vyom_swipe_ensure_trial_v1');
    if (response is! Map) {
      throw const FormatException('Swipe access response is invalid.');
    }
    return SwipeAccess.fromJson(Map<String, dynamic>.from(response));
  }

  Future<void> setDatingEnabled(bool enabled) async {
    final response = await _supabase.rpc(
      'vyom_swipe_set_dating_enabled_v1',
      params: {'p_enabled': enabled},
    );
    if (response != true) {
      throw StateError('Dating discovery preference was not saved.');
    }
  }

  Future<SwipePage> loadCandidates({
    int limit = 12,
    DateTime? afterCreatedAt,
    String? afterId,
  }) async {
    final response = await _supabase.rpc(
      'vyom_swipe_candidates_v1',
      params: {
        'p_limit': limit,
        'p_after_created_at': afterCreatedAt?.toUtc().toIso8601String(),
        'p_after_id': afterId,
      },
    );
    if (response is! List) {
      throw const FormatException('Swipe discovery response is invalid.');
    }
    if (response.any((row) => row is! Map)) {
      throw const FormatException('Swipe candidate response is invalid.');
    }
    final rows = response.map((row) => Map<String, dynamic>.from(row as Map));
    final profiles = <SwipeProfile>[];
    DateTime? cursorCreatedAt;
    String? cursorId;
    for (final row in rows) {
      final profile = row['profile'];
      if (profile is! Map) {
        throw const FormatException('Swipe candidate response is invalid.');
      }
      profiles.add(SwipeProfile.fromJson(Map<String, dynamic>.from(profile)));
      cursorCreatedAt = DateTime.tryParse(row['created_at']?.toString() ?? '');
      cursorId = row['profile_id']?.toString();
    }
    if (profiles.isNotEmpty && (cursorCreatedAt == null || cursorId == null)) {
      throw const FormatException('Swipe pagination cursor is invalid.');
    }
    return SwipePage(
      profiles: profiles,
      afterCreatedAt: cursorCreatedAt,
      afterId: cursorId,
    );
  }

  Future<SwipeActionResult> recordSwipe({
    required String targetId,
    bool? liked,
    String? action,
  }) async {
    final resolvedAction =
        DatabaseService.normalizeSwipeAction(
          action ?? (liked == false ? 'pass' : 'like'),
        ) ??
        'like';

    if (_client == null) {
      final result = await DatabaseService.instance.recordSwipe(
        targetId: targetId,
        action: resolvedAction,
      );
      if (!result.success) {
        throw StateError(
          result.errorMessage ?? 'Swipe action was not accepted.',
        );
      }
      return SwipeActionResult(
        status: result.matched
            ? 'matched'
            : (result.duplicate
                  ? 'duplicate'
                  : (result.action ?? resolvedAction)),
        conversationId: result.conversationId,
        isNewMatch: result.matched && !result.duplicate,
      );
    }

    final response = await _client.rpc(
      'record_swipe',
      params: {'p_target_id': targetId, 'p_action': resolvedAction},
    );
    final parsed = SwipeRecordResult.fromRpc(
      response,
      requestedAction: resolvedAction,
    );
    if (!parsed.success) {
      throw StateError(parsed.errorMessage ?? 'Swipe action was not accepted.');
    }
    return SwipeActionResult(
      status: parsed.matched
          ? 'matched'
          : (parsed.duplicate
                ? 'duplicate'
                : (parsed.action ?? resolvedAction)),
      conversationId: parsed.conversationId,
      isNewMatch: parsed.matched && !parsed.duplicate,
    );
  }

  Future<List<SwipeMatch>> loadMatches() async {
    final response = await _supabase.rpc('vyom_swipe_matches_v1');
    if (response is! List) {
      throw const FormatException('Swipe matches response is invalid.');
    }
    return response
        .whereType<Map>()
        .map((row) => SwipeMatch.fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<void> retryPendingNotifications() async {
    final response = await _supabase.rpc('vyom_swipe_pending_notifications_v1');
    if (response is! List || response.any((id) => id is! String)) {
      throw const FormatException('Pending Swipe notifications are invalid.');
    }
    for (final matchId in response.cast<String>()) {
      await dispatchMatchNotification(matchId);
    }
  }

  Future<bool> unmatch(String matchId) async {
    final response = await _supabase.rpc(
      'vyom_swipe_unmatch_v1',
      params: {'p_match_id': matchId},
    );
    if (response is! bool) {
      throw const FormatException('Unmatch response is invalid.');
    }
    return response;
  }

  Future<void> dispatchMatchNotification(String matchId) async {
    final response = await _supabase.functions.invoke(
      'send-swipe-match-notification',
      body: {'matchId': matchId},
    );
    if (response.status < 200 || response.status >= 300) {
      throw StateError('Swipe match notification dispatch failed.');
    }
  }
}
