import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../models/chat_model.dart';
import '../../features/community/services/community_post_feed_filter.dart';
import '../../features/notifications/models/notification_payload.dart';
import '../../repositories/nearby_discovery_repository.dart';
import '../../repositories/trust_safety_repository.dart';
import '../../../models/profile_model.dart';
import '../utils/app_logger.dart';
import 'auth_service.dart';
import 'storage_media_service.dart';

typedef ProfileAccessStatus = ({
  bool isPrivate,
  bool isConnected,
  String requestStatus,
  String requestDirection,
});
typedef OutgoingConnectStates = ({Set<String> pending, Set<String> connected});

class SwipeRecordResult {
  const SwipeRecordResult({
    required this.success,
    this.matched = false,
    this.conversationId,
    this.duplicate = false,
    this.action,
    this.errorMessage,
  });

  final bool success;
  final bool matched;
  final String? conversationId;
  final bool duplicate;
  final String? action;
  final String? errorMessage;

  factory SwipeRecordResult.fromRpc(
    dynamic response, {
    required String requestedAction,
  }) {
    if (response is! Map) {
      return const SwipeRecordResult(
        success: false,
        errorMessage: 'Unexpected swipe response from server.',
      );
    }
    final map = Map<String, dynamic>.from(response);
    final rawMatched = map['matched'];
    if (rawMatched is! bool) {
      return const SwipeRecordResult(
        success: false,
        errorMessage: 'Invalid match status in swipe response.',
      );
    }
    final conversationId = map['conversation_id']?.toString().trim();
    if (rawMatched && (conversationId == null || conversationId.isEmpty)) {
      return const SwipeRecordResult(
        success: false,
        errorMessage: 'Match was recorded without a valid conversation.',
      );
    }
    if (!rawMatched && conversationId != null && conversationId.isNotEmpty) {
      return const SwipeRecordResult(
        success: false,
        errorMessage: 'Unexpected conversation returned for non-match swipe.',
      );
    }
    return SwipeRecordResult(
      success: true,
      matched: rawMatched,
      conversationId: rawMatched ? conversationId : null,
      duplicate: map['duplicate'] == true,
      action: map['action']?.toString() ?? requestedAction,
    );
  }
}

/// Database Service connecting to live Supabase PostgreSQL backend
class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  final ValueNotifier<int> _followStatsRevision = ValueNotifier<int>(0);
  final ValueNotifier<int> _userControlsRevision = ValueNotifier<int>(0);
  final ValueNotifier<int> _connectStateRevision = ValueNotifier<int>(0);
  final ValueNotifier<int> _communityMembershipRevision = ValueNotifier<int>(0);
  final Set<String> _inFlightSwipes = <String>{};
  RealtimeChannel? _followStatsRealtimeChannel;

  void ensureFollowStatsRealtimeSubscribed() {
    final client = _client;
    if (client == null || _followStatsRealtimeChannel != null) return;
    _followStatsRealtimeChannel = client
        .channel('vyom_user_follows_live')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'user_follows',
          callback: (_) {
            _followStatsRevision.value++;
          },
        )
        .subscribe();
  }

  ValueListenable<int> get followStatsChanges => _followStatsRevision;
  ValueListenable<int> get userControlsChanges => _userControlsRevision;
  ValueListenable<int> get connectStateChanges => _connectStateRevision;
  ValueListenable<int> get communityMembershipChanges =>
      _communityMembershipRevision;

  void _notifyFollowStatsChanged() {
    _followStatsRevision.value++;
  }

  void _notifyUserControlsChanged() {
    _userControlsRevision.value++;
  }

  void _notifyConnectStateChanged() {
    _connectStateRevision.value++;
  }

  void _notifyCommunityMembershipChanged() {
    _communityMembershipRevision.value++;
  }

  String? _cachedCommunityUserId;
  List<Map<String, dynamic>>? _cachedCommunities;
  List<Map<String, dynamic>>? _cachedMyCommunities;
  final Set<String> _cachedJoinedCommunityIds = <String>{};

  void _ensureCommunityCacheScope() {
    final uid = currentUserId;
    if (_cachedCommunityUserId != uid) {
      _cachedCommunityUserId = uid;
      _cachedCommunities = null;
      _cachedMyCommunities = null;
      _cachedJoinedCommunityIds.clear();
    }
  }

  List<Map<String, dynamic>> get cachedCommunities {
    _ensureCommunityCacheScope();
    return List<Map<String, dynamic>>.unmodifiable(
      _cachedCommunities ?? const [],
    );
  }

  List<Map<String, dynamic>> get cachedMyCommunities {
    _ensureCommunityCacheScope();
    return List<Map<String, dynamic>>.unmodifiable(
      _cachedMyCommunities ?? const [],
    );
  }

  bool isCachedCommunityJoined(String? communityId) {
    if (communityId == null || communityId.isEmpty) return false;
    _ensureCommunityCacheScope();
    return _cachedJoinedCommunityIds.contains(communityId);
  }

  void _updateCachedCommunityMembership(
    String communityId, {
    required bool joined,
    String? pendingRequestType,
    String? role,
  }) {
    _ensureCommunityCacheScope();
    if (joined) {
      _cachedJoinedCommunityIds.add(communityId);
    } else {
      _cachedJoinedCommunityIds.remove(communityId);
    }
    if (_cachedCommunities != null) {
      _cachedCommunities = _cachedCommunities!.map((row) {
        if (row['id']?.toString() != communityId) return row;
        return {
          ...row,
          'is_joined': joined,
          if (role != null) 'membership_role': role,
          if (joined)
            'pending_request_type': null
          else if (pendingRequestType != null)
            'pending_request_type': pendingRequestType,
        };
      }).toList();
    }
    if (!joined && _cachedMyCommunities != null) {
      _cachedMyCommunities = _cachedMyCommunities!
          .where((row) => row['id']?.toString() != communityId)
          .toList();
    }
  }

  SupabaseClient? get _client {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Returns the current authenticated user's ID, or null
  String? get currentUserId =>
      AuthService.instance.currentUser?.id ??
      AuthService.instance.currentSession?.user.id;

  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  bool _isValidUuid(String id) => _uuidRegex.hasMatch(id);

  /// Only persisted VYOM account UUIDs can be followed in `user_follows`.
  bool isFollowableUserId(String id) => _isValidUuid(id);

  Future<bool> isAdultAccount() async {
    final client = _client;
    final userId = currentUserId;
    if (client == null || userId == null) return false;
    try {
      final row = await client
          .from('user_profiles')
          .select('account_eligibility')
          .eq('user_id', userId)
          .maybeSingle();
      return row?['account_eligibility'] == 'eligible_adult';
    } catch (error) {
      AppLogger.log('Adult eligibility lookup failed: $error');
      return false;
    }
  }

  /// Parse tags from either a JSON list, comma-separated, or space-separated string.
  static List<String> _parseTags(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      final list = raw
          .map((e) => e.toString().trim().replaceFirst(RegExp(r'^#'), ''))
          .where((e) => e.isNotEmpty && e.toLowerCase() != 'barg')
          .toList();
      return list;
    }
    final str = raw.toString().trim();
    if (str.isEmpty) return [];
    if (str.contains(',')) {
      return str
          .split(',')
          .map((e) => e.trim().replaceFirst(RegExp(r'^#'), ''))
          .where((e) => e.isNotEmpty && e.toLowerCase() != 'barg')
          .toList();
    }
    return str
        .split(RegExp(r'\s+'))
        .map((e) => e.replaceFirst(RegExp(r'^#'), ''))
        .where((e) => e.isNotEmpty && e.toLowerCase() != 'barg')
        .toList();
  }

  @visibleForTesting
  static ({int start, int end, int limit}) normalizeDiscoverPageRange({
    int limit = 20,
    int offset = 0,
  }) {
    final safeLimit = limit.clamp(1, 50);
    final safeOffset = offset < 0 ? 0 : offset;
    return (
      start: safeOffset,
      end: safeOffset + safeLimit - 1,
      limit: safeLimit,
    );
  }

  /// Fetch discovery profiles from the privacy-filtered discovery view.
  Future<List<ProfileModel>> fetchDiscoverProfiles({
    double? nearbyRadiusKm,
    int limit = 20,
    int offset = 0,
  }) async {
    final client = _client;
    if (client == null || currentUserId == null) return [];

    final page = normalizeDiscoverPageRange(limit: limit, offset: offset);
    var nearbyProfiles = <ProfileModel>[];
    if (nearbyRadiusKm != null) {
      try {
        final response = await client.rpc(
          'nearby_profiles_v1',
          params: {'p_radius_km': nearbyRadiusKm, 'p_limit': page.limit},
        );
        final rows = List<Map<String, dynamic>>.from(response as List);
        nearbyProfiles = rows
            .map((row) {
              final profile = Map<String, dynamic>.from(row['profile'] as Map);
              final distanceKm = (row['distance_km'] as num?)?.toDouble();
              if (distanceKm != null) {
                profile['distance_miles'] = distanceKm * 0.621371;
              }
              return profile;
            })
            .where((map) {
              if (map['id']?.toString() == currentUserId) return false;
              if (map['is_suspended'] == true || map['is_incognito'] == true) {
                return false;
              }
              return (map['first_name']?.toString().trim().isNotEmpty ==
                      true) ||
                  (map['full_name']?.toString().trim().isNotEmpty == true) ||
                  (map['barg_full_name']?.toString().trim().isNotEmpty == true);
            })
            .map(_profileFromMap)
            .toList();
      } catch (error) {
        debugPrint(
          'Nearby profile query unavailable; using the standard discovery feed: $error',
        );
      }
    }

    try {
      List<dynamic> data;
      try {
        final rpcRes = await client.rpc(
          'get_discoverable_profiles_v1',
          params: {'p_limit': page.limit, 'p_offset': page.start},
        );
        data = rpcRes as List<dynamic>;
      } catch (_) {
        final response = await client
            .from('discoverable_profiles_v2')
            .select()
            .order('created_at', ascending: false)
            .order('id', ascending: false)
            .range(page.start, page.end);
        data = response as List<dynamic>;
      }

      final standardProfiles = data
          .where((json) {
            final map = json as Map<String, dynamic>;
            if (currentUserId != null &&
                map['id']?.toString() == currentUserId) {
              return false;
            }
            if (map['is_suspended'] == true || map['is_incognito'] == true) {
              return false;
            }
            return (map['first_name']?.toString().trim().isNotEmpty == true) ||
                (map['full_name']?.toString().trim().isNotEmpty == true) ||
                (map['barg_full_name']?.toString().trim().isNotEmpty == true) ||
                (map['email']?.toString().trim().isNotEmpty == true);
          })
          .map((json) => _profileFromMap(json as Map<String, dynamic>))
          .toList();

      if (nearbyProfiles.isEmpty) return standardProfiles;
      final seenIds = nearbyProfiles.map((p) => p.id).toSet();
      return [
        ...nearbyProfiles,
        ...standardProfiles.where((p) => seenIds.add(p.id)),
      ];
    } catch (e) {
      debugPrint('Error fetching discover profiles: $e');
      return nearbyProfiles;
    }
  }

  /// Strictly fetches discoverable adult users within [radiusKm] (default 25 km)
  /// of the signed-in user's synced location. Never falls back to global users.
  Future<List<ProfileModel>> fetchNearbyInvitees({
    double radiusKm = 25,
    int limit = 40,
  }) async {
    final client = _client;
    if (client == null || currentUserId == null) return [];
    final safeRadius = radiusKm.clamp(1.0, 100.0).toDouble();
    final safeLimit = limit.clamp(1, 100);
    try {
      final response = await client.rpc(
        'nearby_profiles_v1',
        params: {'p_radius_km': safeRadius, 'p_limit': safeLimit},
      );
      final rows = List<Map<String, dynamic>>.from(response as List);
      final out = <ProfileModel>[];
      for (final row in rows) {
        final distanceKm = (row['distance_km'] as num?)?.toDouble();
        if (distanceKm == null || distanceKm > safeRadius) continue;
        final profile = Map<String, dynamic>.from(row['profile'] as Map);
        if (profile['id']?.toString() == currentUserId) continue;
        if (profile['is_suspended'] == true ||
            profile['is_incognito'] == true) {
          continue;
        }
        final hasName =
            (profile['first_name']?.toString().trim().isNotEmpty == true) ||
            (profile['full_name']?.toString().trim().isNotEmpty == true) ||
            (profile['barg_full_name']?.toString().trim().isNotEmpty == true);
        if (!hasName) continue;
        profile['distance_miles'] = distanceKm * 0.621371;
        out.add(_profileFromMap(profile));
      }
      return out;
    } catch (error) {
      debugPrint('Error fetching 25km nearby invitees: $error');
      return [];
    }
  }

  static ProfileModel _profileFromMap(Map<String, dynamic> map) {
    final emailName = map['email']?.toString().split('@').first.trim() ?? '';
    final name = (map['first_name']?.toString().trim().isNotEmpty == true)
        ? map['first_name'].toString().trim()
        : (map['full_name']?.toString().trim().isNotEmpty == true)
        ? map['full_name'].toString().trim()
        : (map['barg_full_name']?.toString().trim().isNotEmpty == true)
        ? map['barg_full_name'].toString().trim()
        : (emailName.isNotEmpty ? emailName : 'VYOM Member');
    final bio = (map['bio']?.toString().trim().isNotEmpty == true)
        ? map['bio'].toString().trim()
        : (map['barg_biography']?.toString().trim() ?? '');
    final profession = (map['profession']?.toString().trim().isNotEmpty == true)
        ? map['profession'].toString().trim()
        : (map['archetype']?.toString().trim().isNotEmpty == true
              ? map['archetype'].toString().trim()
              : (map['barg_username']?.toString().trim().isNotEmpty == true
                    ? '@${map['barg_username']}'
                    : 'VYOM Member'));
    final location = (map['city']?.toString().trim().isNotEmpty == true)
        ? map['city'].toString().trim()
        : ((map['location']?.toString().trim().isNotEmpty == true)
              ? map['location'].toString().trim()
              : 'India');

    String imageUrl = '';
    final avatarUrls = map['avatar_urls'];
    if (avatarUrls is List && avatarUrls.isNotEmpty) {
      for (final item in avatarUrls) {
        final candidate = item?.toString().trim() ?? '';
        if (candidate.isNotEmpty) {
          imageUrl = candidate;
          break;
        }
      }
    }
    if (imageUrl.isEmpty &&
        map['avatar_url']?.toString().trim().isNotEmpty == true) {
      imageUrl = map['avatar_url'].toString().trim();
    }
    if (imageUrl.isEmpty &&
        map['photo_url']?.toString().trim().isNotEmpty == true) {
      imageUrl = map['photo_url'].toString().trim();
    }
    if (imageUrl.isEmpty) {
      imageUrl = bargProfileImageUrl(map);
    }

    final rawUsername =
        (map['username']?.toString().trim().isNotEmpty == true
            ? map['username'].toString().trim()
            : map['barg_username']?.toString().trim()) ??
        '';
    final cleanUsername = rawUsername.replaceFirst(RegExp(r'^@+'), '');

    return ProfileModel(
      id: map['id']?.toString() ?? '',
      name: name,
      username: cleanUsername.isNotEmpty ? cleanUsername : null,
      age: (map['age'] as num?)?.toInt() ?? 26,
      profession: profession,
      location: location,
      bio: bio,
      imageUrl: imageUrl,
      gender: map['gender']?.toString(),
      hasKnownAge: map['age'] is num,
      tags: _parseTags(map['tags']),
      // Scores on a profile row are not pair-specific; match surfaces compute
      // a fresh score from the signed-in user's signals and public inputs.
      compatibilityMatch: 0,
      hasPersonalizedMatch: false,
      distanceMiles:
          (map['distance_miles'] as num?)?.toDouble() ??
          ((map['distance_km'] as num?)?.toDouble() ?? 1.2 / 0.621371) *
              0.621371,
      hasKnownDistance:
          map['distance_miles'] is num || map['distance_km'] is num,
      isVerified: map['is_verified'] == true || map['is_official'] == true,
      isOfficial: map['is_official'] == true,
      isPremium: map['is_premium'] == true,
      whyYouMatch: map['why_you_match']?.toString().trim() ?? '',
      zodiac: map['zodiac']?.toString() ?? '',
      emotionalResonance: (map['emotional_resonance'] as num?)?.toDouble() ?? 0,
      archetype: map['archetype']?.toString(),
      attachmentStyle: map['attachment_style']?.toString(),
      loveLanguages: _parseTags(map['love_languages']),
      followersCount: _parseCountFromMap(map, const [
        'followers_count',
        'barg_followers_count',
        'follower_count',
      ]),
      followingCount: _parseCountFromMap(map, const [
        'following_count',
        'followings_count',
        'barg_following_count',
        'barg_follows_count',
      ]),
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? ''),
    );
  }

  static String? normalizeSwipeAction(String action) {
    switch (action.trim().toLowerCase()) {
      case 'like':
        return 'like';
      case 'pass':
        return 'pass';
      case 'super_like':
      case 'superlike':
        return 'super_like';
      default:
        return null;
    }
  }

  /// Record user swipe action ('like', 'pass', 'super_like') via `record_swipe` RPC.
  /// Notifications and mutual-match conversation creation are enforced server-side.
  Future<SwipeRecordResult> recordSwipe({
    required String targetId,
    required String action,
  }) {
    final client = _client;
    return executeRecordSwipe(
      targetId: targetId,
      action: action,
      actorId: currentUserId,
      rpcCaller: client == null
          ? null
          : (rpcName, params) => client.rpc(rpcName, params: params),
    );
  }

  @visibleForTesting
  Future<SwipeRecordResult> executeRecordSwipe({
    required String targetId,
    required String action,
    required String? actorId,
    required Future<dynamic> Function(
      String rpcName,
      Map<String, dynamic> params,
    )?
    rpcCaller,
  }) async {
    final normalizedAction = normalizeSwipeAction(action);
    if (rpcCaller == null ||
        actorId == null ||
        !_isValidUuid(targetId) ||
        targetId == actorId ||
        normalizedAction == null) {
      return const SwipeRecordResult(
        success: false,
        errorMessage: 'Invalid swipe request.',
      );
    }

    if (!_inFlightSwipes.add(targetId)) {
      return const SwipeRecordResult(
        success: false,
        duplicate: true,
        errorMessage: 'Swipe request already in progress.',
      );
    }

    try {
      final response = await rpcCaller('record_swipe', {
        'p_target_id': targetId,
        'p_action': normalizedAction,
      });
      return SwipeRecordResult.fromRpc(
        response,
        requestedAction: normalizedAction,
      );
    } on PostgrestException catch (error) {
      AppLogger.log(
        'record_swipe RPC rejected (${error.code}): ${error.message}',
      );
      return SwipeRecordResult(
        success: false,
        errorMessage: error.message.isNotEmpty
            ? error.message
            : 'Could not record swipe.',
      );
    } catch (error) {
      AppLogger.log('record_swipe backend dependency failed: $error');
      return const SwipeRecordResult(
        success: false,
        errorMessage: 'Network error while recording swipe.',
      );
    } finally {
      _inFlightSwipes.remove(targetId);
    }
  }

  /// Authoritative server-side age verification status from `get_my_age_verification_status_v1`.
  /// Never reads or caches `date_of_birth_private`.
  Future<Map<String, dynamic>?> fetchMyAgeVerificationStatus() async {
    final client = _client;
    if (client == null || currentUserId == null) return null;
    try {
      final result = await client.rpc('get_my_age_verification_status_v1');
      if (result is Map) {
        return Map<String, dynamic>.from(result);
      }
    } catch (e) {
      debugPrint('Could not load server age verification status: $e');
    }
    return null;
  }

  /// Verify DOB before profile writes. Pending teen consent keeps the account
  /// restricted; route and backend gates control social access until approval.
  Future<void> verifyAgeEligibility({
    required DateTime dateOfBirth,
    String? parentGuardianEmail,
  }) async {
    final client = _client;
    if (client == null) {
      throw StateError('Age eligibility service is unavailable.');
    }
    final result = await client.rpc(
      'verify_my_dob_v2',
      params: {
        'p_dob':
            '${dateOfBirth.year.toString().padLeft(4, '0')}-'
            '${dateOfBirth.month.toString().padLeft(2, '0')}-'
            '${dateOfBirth.day.toString().padLeft(2, '0')}',
        'p_parent_email': parentGuardianEmail,
      },
    );
    if (result is! Map || result['eligible'] != true) {
      throw StateError('The backend could not verify age eligibility.');
    }
  }

  /// Update current user's private/public profile flag on `public.profiles`.
  Future<bool> setProfilePrivate(bool isPrivate) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) return false;
    try {
      final updated = await client
          .from('profiles')
          .update({'is_private': isPrivate})
          .eq('id', myId)
          .select('id')
          .maybeSingle();
      if (updated == null) {
        debugPrint('Profile privacy update affected no profile row.');
        return false;
      }
      return true;
    } catch (e) {
      debugPrint('Error updating profile privacy flag: $e');
      return false;
    }
  }

  /// Read profile privacy and connect state. Null means the state is unknown.
  Future<ProfileAccessStatus?> fetchProfileAccessStatus(String targetId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        targetId.isEmpty ||
        !_isValidUuid(targetId)) {
      return null;
    }
    if (targetId == myId) {
      return (
        isPrivate: false,
        isConnected: true,
        requestStatus: 'accepted',
        requestDirection: 'accepted',
      );
    }

    try {
      final resp = await client.rpc(
        'get_profile_access_status_v1',
        params: {'p_target_id': targetId},
      );
      var status = parseProfileAccessStatusResponse(resp);
      if (status.requestStatus == 'pending' &&
          status.requestDirection == 'unknown') {
        final outgoing = await client
            .from('friend_requests')
            .select('id')
            .eq('requester_id', myId)
            .eq('recipient_id', targetId)
            .eq('status', 'pending')
            .limit(1);
        var direction = 'unknown';
        if ((outgoing as List).isNotEmpty) {
          direction = 'outgoing';
        } else {
          final incoming = await client
              .from('friend_requests')
              .select('id')
              .eq('requester_id', targetId)
              .eq('recipient_id', myId)
              .eq('status', 'pending')
              .limit(1);
          if ((incoming as List).isNotEmpty) direction = 'incoming';
        }
        status = (
          isPrivate: status.isPrivate,
          isConnected: status.isConnected,
          requestStatus: status.requestStatus,
          requestDirection: direction,
        );
      }
      return status;
    } catch (e) {
      debugPrint('Error fetching profile access status via RPC: $e');
      return null;
    }
  }

  @visibleForTesting
  static ({bool directConnected, String? conversationId})
  parseConnectRequestResponse(dynamic response) {
    if (response is! Map ||
        !const {
          'accepted',
          'pending',
        }.contains(response['status']?.toString())) {
      throw const FormatException(
        'Connect request response did not contain a valid status.',
      );
    }

    final conversationId = response['conversation_id'];
    if (conversationId != null && conversationId is! String) {
      throw const FormatException(
        'Connect request response contained an invalid conversation ID.',
      );
    }
    return (
      directConnected: response['status'] == 'accepted',
      conversationId: conversationId as String?,
    );
  }

  @visibleForTesting
  static ProfileAccessStatus parseProfileAccessStatusResponse(
    dynamic response,
  ) {
    if (response is! Map ||
        response['is_private'] is! bool ||
        response['is_connected'] is! bool ||
        response['request_status'] is! String) {
      throw const FormatException(
        'Profile access status response was incomplete.',
      );
    }

    final requestStatus = response['request_status'] as String;
    if (!const {
      'none',
      'pending',
      'accepted',
      'rejected',
    }.contains(requestStatus)) {
      throw const FormatException(
        'Profile access status contains an unknown request state.',
      );
    }

    final rawDirection = response['request_direction'];
    final requestDirection = rawDirection is String ? rawDirection : 'unknown';
    if (!const {
      'none',
      'incoming',
      'outgoing',
      'accepted',
      'unknown',
    }.contains(requestDirection)) {
      throw const FormatException(
        'Profile access status contains an unknown request direction.',
      );
    }

    return (
      isPrivate: response['is_private'] as bool,
      isConnected: requestStatus == 'accepted',
      requestStatus: requestStatus,
      requestDirection: requestDirection,
    );
  }

  /// Send a connect request to [targetId] via `send_friend_request` RPC.
  /// Public profiles connect directly and notify the recipient;
  /// private profiles create a pending connect request awaiting approval.
  Future<({bool success, bool directConnected, String? conversationId})>
  sendConnectRequestDetailed(String targetId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        targetId.isEmpty ||
        targetId == myId) {
      return (success: false, directConnected: false, conversationId: null);
    }

    if (!_isValidUuid(targetId)) {
      return (success: false, directConnected: false, conversationId: null);
    }

    dynamic response;
    try {
      response = await client.rpc(
        'send_friend_request',
        params: {'p_recipient_id': targetId},
      );
    } on PostgrestException catch (e) {
      if (e.code == '23503') {
        try {
          final targetProfile = await client
              .from('profiles')
              .select('id')
              .eq('id', targetId)
              .maybeSingle();
          if (targetProfile != null) {
            await client.from('user_follows').upsert({
              'follower_id': myId,
              'target_id': targetId,
            }, onConflict: 'follower_id,target_id');
            _setCachedFollow(myId, targetId, true);
            _notifyFollowStatsChanged();
            _notifyConnectStateChanged();
            return (success: true, directConnected: true, conversationId: null);
          }
        } catch (fallbackErr) {
          debugPrint('Follow fallback for legacy profile failed: $fallbackErr');
        }
      }
      debugPrint('Error sending friend request: $e');
      return (success: false, directConnected: false, conversationId: null);
    } catch (e) {
      debugPrint('Error sending friend request: $e');
      return (success: false, directConnected: false, conversationId: null);
    }

    late final ({bool directConnected, String? conversationId}) result;
    try {
      result = parseConnectRequestResponse(response);
    } catch (error) {
      debugPrint('send_friend_request returned an invalid response: $error');
      return (success: false, directConnected: false, conversationId: null);
    }

    final directConnected = result.directConnected;
    final convId = result.conversationId;
    _notifyConnectStateChanged();
    if (directConnected) {
      _setCachedFollow(myId, targetId, true);
      _notifyFollowStatsChanged();
    }

    try {
      final myName = await _myDisplayName();
      await _notifyUser(
        recipientId: targetId,
        baseType: directConnected ? 'match' : 'connect_request',
        title: directConnected ? 'New Connection' : 'New Connect Request',
        body: directConnected
            ? '$myName connected with you!'
            : '$myName sent you a connect request.',
        actorId: myId,
        targetId: directConnected ? (convId ?? myId) : myId,
      );
    } catch (error) {
      debugPrint('Connect request notification could not be sent: $error');
    }
    return (
      success: true,
      directConnected: directConnected,
      conversationId: convId,
    );
  }

  /// Send a connect request to [targetId] via `send_friend_request` RPC and notify them if possible.
  Future<bool> sendConnectRequest(String targetId) async {
    final result = await sendConnectRequestDetailed(targetId);
    return result.success;
  }

  /// Search VYOM user profiles by name (case-insensitive), excluding self and blocked/muted users.
  Future<List<ProfileModel>> searchProfiles(
    String query, {
    int limit = 25,
  }) async {
    final client = _client;
    final myId = currentUserId;
    final trimmed = query.trim();
    if (client == null || myId == null || trimmed.isEmpty) return [];

    // Strip leading @ and escape PostgREST ILIKE wildcards/commas/parens.
    final noAt = trimmed.startsWith('@')
        ? trimmed.substring(1).trim()
        : trimmed;
    final sanitized = noAt
        .replaceAll(RegExp(r'[,()%]'), '')
        .replaceAll('*', '');
    if (sanitized.isEmpty) return [];

    try {
      final hiddenIds = await fetchBlockedAndMutedIds();
      List<dynamic> rows;
      try {
        final rpcRows = await client.rpc(
          'get_discoverable_profiles_v1',
          params: {'p_limit': limit, 'p_offset': 0, 'p_search': sanitized},
        );
        rows = rpcRows as List<dynamic>;
      } catch (_) {
        try {
          rows = await client
              .from('discoverable_profiles_v2')
              .select()
              .neq('id', myId)
              .or(
                'first_name.ilike.%$sanitized%,city.ilike.%$sanitized%,profession.ilike.%$sanitized%',
              )
              .limit(limit);
        } catch (_) {
          rows = const [];
        }
      }
      if (rows.isEmpty) {
        try {
          rows = await client
              .from('profiles')
              .select()
              .neq('id', myId)
              .or(
                'username.ilike.%$sanitized%,full_name.ilike.%$sanitized%,first_name.ilike.%$sanitized%,barg_username.ilike.%$sanitized%,barg_full_name.ilike.%$sanitized%',
              )
              .limit(limit);
        } on PostgrestException catch (e) {
          if (e.code != '42703') rethrow;
          rows = await client
              .from('profiles')
              .select()
              .neq('id', myId)
              .or(
                'full_name.ilike.%$sanitized%,first_name.ilike.%$sanitized%,barg_username.ilike.%$sanitized%,barg_full_name.ilike.%$sanitized%',
              )
              .limit(limit);
        }
      }

      final profiles = rows
          .map((json) => _profileFromMap(json as Map<String, dynamic>))
          .where((p) => p.id.isNotEmpty && !hiddenIds.contains(p.id))
          .toList();
      final seenIds = profiles.map((p) => p.id).toSet();
      final seenHandles = profiles
          .map((p) => p.profession.trim().toLowerCase())
          .where((h) => h.startsWith('@'))
          .toSet();

      if (profiles.length < limit) {
        try {
          final bargAll = await fetchBargProfiles(limit: 100);
          final qLower = sanitized.toLowerCase();
          final matchedBarg = bargAll.where((row) {
            final vals = [
              row['full_name'],
              row['first_name'],
              row['barg_full_name'],
              row['barg_username'],
            ];
            return vals.any(
              (v) => v != null && v.toString().toLowerCase().contains(qLower),
            );
          });
          for (final row in matchedBarg) {
            final model = bargProfileToModel(row);
            final handle = model.profession.trim().toLowerCase();
            if (model.id.isEmpty ||
                model.id == myId ||
                hiddenIds.contains(model.id)) {
              continue;
            }
            if (!seenIds.add(model.id)) continue;
            if (handle.startsWith('@') && !seenHandles.add(handle)) continue;
            profiles.add(model);
            if (profiles.length >= limit) break;
          }
        } catch (e) {
          debugPrint('Error searching legacy profiles: $e');
        }
      }
      return profiles;
    } catch (e) {
      debugPrint('Error searching profiles: $e');
      return [];
    }
  }

  /// Search Community posts, BARG posts, and Vibe reels by hashtag (`#tag`) or keyword.
  Future<List<Map<String, dynamic>>> searchPostsByHashtagOrText(
    String query, {
    int limit = 25,
  }) async {
    final client = _client;
    final trimmed = query.trim();
    if (client == null || currentUserId == null || trimmed.isEmpty) return [];

    final isHashtag = trimmed.startsWith('#');
    final cleanTag = (isHashtag ? trimmed.substring(1) : trimmed)
        .replaceAll(RegExp(r'[,()%]'), '')
        .replaceAll('*', '')
        .trim();
    if (cleanTag.isEmpty) return [];
    final pattern = isHashtag ? '#$cleanTag' : cleanTag;

    final results = <Map<String, dynamic>>[];
    final seenIds = <String>{};

    // 1. Community Posts
    try {
      final communityRows = await client
          .from('community_posts')
          .select()
          .or(
            'title.ilike.%$pattern%,content.ilike.%$pattern%,circle_name.ilike.%$pattern%',
          )
          .order('created_at', ascending: false)
          .limit(limit);
      for (final raw in (communityRows as List)) {
        final row = Map<String, dynamic>.from(raw as Map);
        final id = 'cp_${row['id']}';
        if (!seenIds.add(id)) continue;
        final title = row['title']?.toString().trim() ?? '';
        final content = row['content']?.toString().trim() ?? '';
        final mediaUrl =
            (row['media_object_key'] ?? row['media_url'])?.toString().trim() ??
            '';
        results.add({
          'id': id,
          'kind': 'community_post',
          'title': title.isNotEmpty
              ? title
              : (content.isNotEmpty ? content : '#$cleanTag Post'),
          'subtitle': [
            if ((row['circle_name']?.toString().trim() ?? '').isNotEmpty)
              row['circle_name'].toString().trim(),
            if (content.isNotEmpty && title.isNotEmpty) content,
          ].join(' • '),
          'image': mediaUrl.isNotEmpty ? mediaUrl : null,
          'category': isHashtag ? 'Hashtag Post' : 'Community Post',
        });
      }
    } catch (e) {
      debugPrint('Community hashtag search notice: $e');
    }

    // 2. BARG Posts
    try {
      final bargRows = await client
          .from('barg_posts')
          .select()
          .ilike('barg_caption', '%$pattern%')
          .limit(limit);
      for (final raw in (bargRows as List)) {
        final row = Map<String, dynamic>.from(raw as Map);
        final id = 'bp_${row['barg_id']}';
        if (!seenIds.add(id)) continue;
        final media = extractBargMedia(row);
        final caption = row['barg_caption']?.toString().trim() ?? '';
        final author = row['barg_username']?.toString().trim() ?? 'Creator';
        results.add({
          'id': id,
          'kind': 'barg_post',
          'title': caption.isNotEmpty ? caption : '#$cleanTag Post',
          'subtitle': '@$author',
          'image': media.imageUrl,
          'category': isHashtag ? 'Hashtag Post' : 'Post',
        });
      }
    } catch (e) {
      debugPrint('BARG hashtag search notice: $e');
    }

    // 3. Vibe Reels
    try {
      final reelRows = await client
          .from('vyom_reels')
          .select()
          .or('caption.ilike.%$pattern%,prompt.ilike.%$pattern%')
          .limit(limit);
      for (final raw in (reelRows as List)) {
        final row = Map<String, dynamic>.from(raw as Map);
        final id = 'vr_${row['id']}';
        if (!seenIds.add(id)) continue;
        final caption =
            (row['caption'] ?? row['prompt'])?.toString().trim() ?? '';
        results.add({
          'id': id,
          'kind': 'vibe_reel',
          'title': caption.isNotEmpty ? caption : '#$cleanTag Vibe',
          'subtitle': 'Vibe Reel',
          'image': row['thumbnail_url']?.toString(),
          'category': isHashtag ? 'Hashtag Vibe' : 'Vibe Reel',
        });
      }
    } catch (e) {
      debugPrint('Vibe hashtag search notice: $e');
    }

    return results.take(limit).toList();
  }

  /// Fetch outgoing pending requests and accepted connections separately.
  Future<OutgoingConnectStates> fetchOutgoingConnectStates() async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) {
      return (pending: <String>{}, connected: <String>{});
    }
    try {
      final rows = await Future.wait([
        client
            .from('friend_requests')
            .select('requester_id, recipient_id, status')
            .eq('requester_id', myId)
            .inFilter('status', ['pending', 'accepted']),
        client
            .from('friend_requests')
            .select('requester_id, recipient_id, status')
            .eq('recipient_id', myId)
            .eq('status', 'accepted'),
        client.from('user_follows').select('target_id').eq('follower_id', myId),
      ]);
      final pending = <String>{};
      final connected = <String>{};
      final allRows = <dynamic>[...(rows[0] as List), ...(rows[1] as List)];
      for (final row in allRows) {
        final relation = Map<String, dynamic>.from(row as Map);
        final otherId = relation['requester_id'] == myId
            ? relation['recipient_id']?.toString()
            : relation['requester_id']?.toString();
        if (otherId == null || !isFollowableUserId(otherId)) continue;
        if (relation['status'] == 'accepted') {
          connected.add(otherId);
        } else if (relation['status'] == 'pending' &&
            relation['requester_id'] == myId) {
          pending.add(otherId);
        }
      }
      for (final row in rows[2] as List) {
        final targetId = (row as Map)['target_id']?.toString();
        if (targetId != null &&
            isFollowableUserId(targetId) &&
            !pending.contains(targetId)) {
          connected.add(targetId);
        }
      }
      return (pending: pending, connected: connected);
    } catch (e) {
      debugPrint('Error fetching sent connect requests: $e');
      rethrow;
    }
  }

  /// Fetch IDs with either an outgoing request or an accepted connection.
  Future<Set<String>> fetchSentConnectRequestIds() async {
    final states = await fetchOutgoingConnectStates();
    return {...states.pending, ...states.connected};
  }

  /// Fetch incoming pending connect requests from other users.
  Future<List<ProfileModel>> fetchIncomingConnectRequests() async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) return [];
    try {
      final incomingRows = await client
          .from('friend_requests')
          .select('requester_id')
          .eq('recipient_id', myId)
          .eq('status', 'pending');

      final pendingIds = (incomingRows as List)
          .map(
            (r) =>
                (r as Map<String, dynamic>)['requester_id']?.toString() ?? '',
          )
          .where((id) => id.isNotEmpty && id != myId)
          .toSet()
          .toList();

      if (pendingIds.isEmpty) return [];

      final profileRows = await client
          .from('profiles')
          .select()
          .inFilter('id', pendingIds);

      return (profileRows as List)
          .map((json) => _profileFromMap(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('Error fetching incoming connect requests: $e');
      return [];
    }
  }

  /// Accept an incoming connect request from [senderId] via `respond_friend_request` RPC.
  Future<String?> acceptConnectRequest(String senderId) async {
    final result = await acceptConnectRequestDetailed(senderId);
    return result.conversationId;
  }

  Future<({bool success, String? conversationId})> acceptConnectRequestDetailed(
    String senderId,
  ) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        senderId == myId ||
        !_isValidUuid(senderId)) {
      return (success: false, conversationId: null);
    }

    String? convId;
    var requestAccepted = false;
    try {
      final reqRows = await client
          .from('friend_requests')
          .select('id')
          .eq('requester_id', senderId)
          .eq('recipient_id', myId)
          .eq('status', 'pending')
          .limit(1);
      final list = reqRows as List;
      if (list.isNotEmpty) {
        final reqId = (list.first as Map<String, dynamic>)['id']?.toString();
        if (reqId != null && reqId.isNotEmpty) {
          final resp = await client.rpc(
            'respond_friend_request',
            params: {'p_request_id': reqId, 'p_accept': true},
          );
          if (resp is Map && resp['accepted'] == true) {
            requestAccepted = true;
            if (resp['conversation_id'] != null) {
              convId = resp['conversation_id'].toString();
            }
          } else {
            throw StateError('Connect request acceptance was not confirmed.');
          }
        }
      }
    } catch (e) {
      debugPrint('Error accepting friend request: $e');
    }

    if (!requestAccepted) return (success: false, conversationId: null);
    _notifyConnectStateChanged();
    try {
      convId ??= await getOrCreateConversation(senderId);
    } catch (error) {
      debugPrint('Accepted connection has no conversation yet: $error');
    }

    // Ensure at least the current user's follow row exists even if an older
    // respond_friend_request RPC version hasn't been migrated yet.
    try {
      await client.from('user_follows').upsert({
        'follower_id': myId,
        'target_id': senderId,
      }, onConflict: 'follower_id,target_id');
    } catch (error) {
      AppLogger.log(
        'user_follows fallback upsert skipped (${error.runtimeType}).',
      );
    }
    _setCachedFollow(myId, senderId, true);
    _notifyFollowStatsChanged();

    try {
      final myName = await _myDisplayName();
      await _notifyUser(
        recipientId: senderId,
        baseType: 'match',
        title: 'Connect Request Accepted',
        body: '$myName accepted your connect request! You can now chat.',
        actorId: myId,
        targetId: convId ?? myId,
      );
    } catch (error) {
      debugPrint('Connect acceptance notification could not be sent: $error');
    }
    return (success: true, conversationId: convId);
  }

  /// Reject an incoming connect request from [senderId] via `respond_friend_request` RPC.
  Future<bool> rejectConnectRequest(String senderId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        senderId == myId ||
        !_isValidUuid(senderId)) {
      return false;
    }
    try {
      final reqRows = await client
          .from('friend_requests')
          .select('id')
          .eq('requester_id', senderId)
          .eq('recipient_id', myId)
          .eq('status', 'pending')
          .limit(1);
      final list = reqRows as List;
      if (list.isEmpty) return false;
      final reqId = (list.first as Map<String, dynamic>)['id']?.toString();
      if (reqId == null || reqId.isEmpty) return false;
      final response = await client.rpc(
        'respond_friend_request',
        params: {'p_request_id': reqId, 'p_accept': false},
      );
      final rejected = response is Map && response['accepted'] == false;
      if (rejected) _notifyConnectStateChanged();
      return rejected;
    } catch (e) {
      debugPrint('Error declining friend request: $e');
      return false;
    }
  }

  bool _isMissingRpcError(Object error) {
    if (error is PostgrestException) {
      final code = error.code ?? '';
      final msg = error.message.toLowerCase();
      return code == 'PGRST202' ||
          code == '42883' ||
          msg.contains('could not find the function') ||
          msg.contains('404');
    }
    final text = error.toString().toLowerCase();
    return text.contains('pgrst202') ||
        text.contains('could not find the function');
  }

  Future<bool> removeConnection(String targetId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        targetId == myId ||
        !_isValidUuid(targetId)) {
      return false;
    }
    try {
      final result = await client.rpc(
        'remove_connection_v1',
        params: {'p_target_user_id': targetId},
      );
      if (result != true) return false;
      _setCachedFollow(myId, targetId, false);
      _notifyFollowStatsChanged();
      _notifyConnectStateChanged();
      return true;
    } catch (error) {
      if (_isMissingRpcError(error)) {
        try {
          await client
              .from('friend_requests')
              .delete()
              .eq('status', 'accepted')
              .or(
                'and(requester_id.eq.$myId,recipient_id.eq.$targetId),and(requester_id.eq.$targetId,recipient_id.eq.$myId)',
              );
          _setCachedFollow(myId, targetId, false);
          _notifyFollowStatsChanged();
          _notifyConnectStateChanged();
          return true;
        } catch (fallbackError) {
          debugPrint('Fallback removeConnection error: $fallbackError');
          return false;
        }
      }
      debugPrint('Error removing connection: $error');
      return false;
    }
  }

  /// Submit an identity-verified claim for a legacy BARG profile.
  Future<Map<String, dynamic>> submitBargProfileClaim({
    required String bargUsername,
    required String verificationMethod,
    required String verificationHandle,
    String proofNote = '',
    String? targetProfileId,
    String? bargId,
  }) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) {
      throw StateError('Please sign in to claim a profile.');
    }
    final cleanUsername = bargUsername
        .trim()
        .replaceFirst(RegExp(r'^@+'), '')
        .toLowerCase();
    if (cleanUsername.isEmpty || verificationHandle.trim().isEmpty) {
      throw ArgumentError('Username and verification details are required.');
    }
    try {
      final res = await client.rpc(
        'submit_barg_profile_claim_v1',
        params: {
          'p_barg_username': cleanUsername,
          'p_verification_method': verificationMethod,
          'p_verification_handle': verificationHandle.trim(),
          'p_proof_note': proofNote.trim(),
          if (targetProfileId != null && _isValidUuid(targetProfileId))
            'p_target_profile_id': targetProfileId,
          if (bargId != null && bargId.trim().isNotEmpty)
            'p_barg_id': bargId.trim(),
        },
      );
      return Map<String, dynamic>.from(res as Map);
    } on PostgrestException catch (e) {
      if (_isMissingRpcError(e)) {
        final row = await client
            .from('barg_profile_claims')
            .insert({
              'claimant_user_id': myId,
              if (targetProfileId != null && _isValidUuid(targetProfileId))
                'target_profile_id': targetProfileId,
              if (bargId != null && bargId.trim().isNotEmpty)
                'barg_id': bargId.trim(),
              'barg_username': cleanUsername,
              'verification_method': verificationMethod,
              'verification_handle': verificationHandle.trim(),
              'proof_note': proofNote.trim(),
              'status': 'pending',
            })
            .select()
            .single();
        return Map<String, dynamic>.from(row);
      }
      rethrow;
    }
  }

  /// Fetch the signed-in user's BARG profile claim requests.
  Future<List<Map<String, dynamic>>> fetchMyBargProfileClaims() async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) return [];
    try {
      final rows = await client
          .from('barg_profile_claims')
          .select()
          .eq('claimant_user_id', myId)
          .order('created_at', ascending: false);
      return (rows as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (e) {
      debugPrint('Error fetching BARG profile claims: $e');
      return [];
    }
  }

  /// Follow a registered VYOM member or BARG-origin profile.
  Future<bool> followUser(String targetId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        targetId.isEmpty ||
        targetId == myId ||
        !isFollowableUserId(targetId)) {
      return false;
    }
    var inserted = false;
    try {
      await client.from('user_follows').insert({
        'follower_id': myId,
        'target_id': targetId,
      });
      inserted = true;
    } on PostgrestException catch (error) {
      if (error.code != '23505') {
        debugPrint('Error following user: $error');
        return false;
      }
    } catch (error) {
      debugPrint('Error following user: $error');
      return false;
    }

    _setCachedFollow(myId, targetId, true);
    _notifyFollowStatsChanged();
    if (inserted && _isValidUuid(targetId)) {
      try {
        final myName = await _myDisplayName();
        await _notifyUser(
          recipientId: targetId,
          baseType: 'follow',
          title: 'New Follower',
          body: '$myName started following you.',
          actorId: myId,
          targetId: myId,
        );
      } catch (error) {
        debugPrint('Follow notification could not be sent: $error');
      }
    }
    return true;
  }

  /// Unfollow [targetId].
  Future<bool> unfollowUser(String targetId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        targetId.isEmpty ||
        targetId == myId ||
        !isFollowableUserId(targetId)) {
      return false;
    }
    try {
      await client
          .from('user_follows')
          .delete()
          .eq('follower_id', myId)
          .eq('target_id', targetId);
      _setCachedFollow(myId, targetId, false);
      _notifyFollowStatsChanged();
      return true;
    } catch (e) {
      debugPrint('Error unfollowing user: $e');
      return false;
    }
  }

  Set<String>? _cachedFollowingIds;
  String? _cachedFollowingUserId;
  DateTime? _cachedFollowingAt;

  void _setCachedFollow(String userId, String targetId, bool following) {
    if (_cachedFollowingIds == null || _cachedFollowingUserId != userId) return;
    if (following) {
      _cachedFollowingIds!.add(targetId);
    } else {
      _cachedFollowingIds!.remove(targetId);
    }
    _cachedFollowingAt = DateTime.now();
  }

  /// Fetch IDs of registered VYOM members the current user is following.
  Future<Set<String>> fetchFollowingIds({bool forceRefresh = false}) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) return {};
    if (!forceRefresh &&
        _cachedFollowingIds != null &&
        _cachedFollowingUserId == myId &&
        _cachedFollowingAt != null &&
        DateTime.now().difference(_cachedFollowingAt!) <
            const Duration(minutes: 2)) {
      return Set<String>.from(_cachedFollowingIds!);
    }
    try {
      final rows = await client
          .from('user_follows')
          .select('target_id')
          .eq('follower_id', myId);
      final ids = (rows as List)
          .map(
            (r) => (r as Map<String, dynamic>)['target_id']?.toString() ?? '',
          )
          .where(isFollowableUserId)
          .toSet();
      _cachedFollowingIds = ids;
      _cachedFollowingUserId = myId;
      _cachedFollowingAt = DateTime.now();
      return Set<String>.from(ids);
    } catch (e) {
      debugPrint('Error fetching following IDs: $e');
      rethrow;
    }
  }

  /// Fetch the signed-in user's follow state for one profile.
  ///
  /// Returns null if the state could not be verified, so callers don't
  /// mistake a failed request for an unfollowed profile.
  Future<bool?> fetchFollowStatus(
    String targetId, {
    bool forceRefresh = false,
  }) async {
    final client = _client;
    final myId = currentUserId;
    if (targetId.isEmpty || !isFollowableUserId(targetId) || targetId == myId) {
      return false;
    }
    if (client == null || myId == null) return null;

    if (!forceRefresh &&
        _cachedFollowingIds != null &&
        _cachedFollowingUserId == myId &&
        _cachedFollowingAt != null &&
        DateTime.now().difference(_cachedFollowingAt!) <
            const Duration(minutes: 2)) {
      return _cachedFollowingIds!.contains(targetId);
    }

    try {
      final rows = await client
          .from('user_follows')
          .select('target_id')
          .eq('follower_id', myId)
          .eq('target_id', targetId)
          .limit(1);
      final isFollowing = parseFollowStatusResponse(rows, targetId);
      if (_cachedFollowingIds != null && _cachedFollowingUserId == myId) {
        if (isFollowing) {
          _cachedFollowingIds!.add(targetId);
        } else {
          _cachedFollowingIds!.remove(targetId);
        }
        _cachedFollowingAt = DateTime.now();
      }
      return isFollowing;
    } catch (error) {
      debugPrint('Error fetching follow status for $targetId: $error');
      return null;
    }
  }

  @visibleForTesting
  static bool parseFollowStatusResponse(dynamic response, String targetId) {
    if (response is! List) {
      throw const FormatException('Follow status query returned invalid data.');
    }
    for (final row in response) {
      if (row is! Map || row['target_id'] is! String) {
        throw const FormatException(
          'Follow status query returned an invalid relation.',
        );
      }
      if (row['target_id'] == targetId) return true;
    }
    return false;
  }

  /// Fetch follower and following counts for [targetId].
  Future<({int followers, int following})> fetchFollowStats(
    String targetId,
  ) async {
    final client = _client;
    if (client == null) {
      throw StateError('Follow stats service is not configured.');
    }
    if (targetId.isEmpty) {
      throw ArgumentError.value(targetId, 'targetId');
    }
    ensureFollowStatsRealtimeSubscribed();
    try {
      final response = await client.rpc(
        'get_follow_stats_v1',
        params: {'p_target_id': targetId},
      );
      return parseFollowStatsResponse(response);
    } catch (e) {
      // Row-level policies intentionally hide other users' follow rows, so a
      // direct table-count fallback would silently report partial totals.
      debugPrint('Error fetching follow stats from aggregate RPC: $e');
      rethrow;
    }
  }

  @visibleForTesting
  static ({int followers, int following}) parseFollowStatsResponse(
    dynamic response,
  ) {
    final row = response is List && response.isNotEmpty
        ? response.first
        : response;
    if (row is! Map) {
      throw const FormatException('Follow stats RPC returned no count row.');
    }

    final counts = Map<String, dynamic>.from(row);
    int countFor(String key) {
      final value = counts[key];
      final count = value is int
          ? value
          : value is num
          ? value.toInt()
          : int.tryParse(value?.toString() ?? '');
      if (count == null || count < 0) {
        throw FormatException('Follow stats RPC returned invalid $key.');
      }
      return count;
    }

    return (followers: countFor('followers'), following: countFor('following'));
  }

  /// Fetch follower [ProfileModel] list for [targetId].
  Future<List<ProfileModel>> fetchFollowerProfiles(String targetId) async {
    final client = _client;
    if (client == null || !_isValidUuid(targetId)) return [];
    try {
      final rpcRows = await client.rpc(
        'get_follow_profiles_v1',
        params: {'p_target_id': targetId, 'p_kind': 'followers'},
      );
      if (rpcRows is List) {
        return rpcRows
            .map((r) => _profileFromMap(Map<String, dynamic>.from(r as Map)))
            .toList();
      }
    } catch (e) {
      if (!_isMissingRpcError(e)) {
        debugPrint('Error fetching follower profiles via RPC: $e');
        rethrow;
      }
    }
    try {
      final rows = await client
          .from('user_follows')
          .select('follower_id')
          .eq('target_id', targetId);
      final ids = (rows as List)
          .map(
            (r) => (r as Map<String, dynamic>)['follower_id']?.toString() ?? '',
          )
          .where(isFollowableUserId)
          .toSet()
          .toList();
      return await _resolveProfilesByIds(ids);
    } catch (e) {
      debugPrint('Error fetching follower profiles: $e');
      rethrow;
    }
  }

  /// Fetch following [ProfileModel] list for [userId].
  Future<List<ProfileModel>> fetchFollowingProfiles(String userId) async {
    final client = _client;
    if (client == null || !_isValidUuid(userId)) return [];
    try {
      final rpcRows = await client.rpc(
        'get_follow_profiles_v1',
        params: {'p_target_id': userId, 'p_kind': 'following'},
      );
      if (rpcRows is List) {
        return rpcRows
            .map((r) => _profileFromMap(Map<String, dynamic>.from(r as Map)))
            .toList();
      }
    } catch (e) {
      if (!_isMissingRpcError(e)) {
        debugPrint('Error fetching following profiles via RPC: $e');
        rethrow;
      }
    }
    try {
      final rows = await client
          .from('user_follows')
          .select('target_id')
          .eq('follower_id', userId);
      final ids = (rows as List)
          .map(
            (r) => (r as Map<String, dynamic>)['target_id']?.toString() ?? '',
          )
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
      return await _resolveProfilesByIds(ids);
    } catch (e) {
      debugPrint('Error fetching following profiles: $e');
      rethrow;
    }
  }

  /// Toggle persistent post like for any Explore/Community/Reel/BARG post.
  Future<bool> toggleExplorePostLike(String postId, bool like) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null || postId.isEmpty) return false;
    try {
      bool success = false;
      if (postId.startsWith('reel_')) {
        final reelUuid = postId.substring(5);
        if (_isValidUuid(reelUuid)) {
          final res = await toggleVibeReelLike(reelId: reelUuid, like: like);
          if (res != null) {
            success = res.liked == like;
          } else {
            if (like) {
              await client.from('vyom_reel_likes').upsert({
                'reel_id': reelUuid,
                'user_id': myId,
              }, onConflict: 'reel_id,user_id');
            } else {
              await client
                  .from('vyom_reel_likes')
                  .delete()
                  .eq('reel_id', reelUuid)
                  .eq('user_id', myId);
            }
            success = true;
          }
        }
      } else if (postId.startsWith('barg_')) {
        final bargPostId = postId.substring(5);
        if (bargPostId.isNotEmpty) {
          try {
            if (like) {
              await client.from('barg_vyom_post_likes').upsert({
                'barg_post_id': bargPostId,
                'barg_user_id': myId,
                'barg_reaction': 'like',
              }, onConflict: 'barg_post_id,barg_user_id');
            } else {
              await client
                  .from('barg_vyom_post_likes')
                  .delete()
                  .eq('barg_post_id', bargPostId)
                  .eq('barg_user_id', myId);
            }
            success = true;
          } catch (e) {
            debugPrint('barg_vyom_post_likes fallback to local prefs: $e');
            success = true;
          }
        }
      } else {
        final cleanId = postId.startsWith('comm_')
            ? postId.substring(5)
            : postId;
        if (_isValidUuid(cleanId)) {
          success = await togglePostLike(cleanId, like);
        }
      }
      if (success) {
        await _setLocalIdMembership('vyom_liked_posts_$myId', postId, like);
      }
      return success;
    } catch (e) {
      debugPrint('Error toggling post like: $e');
      return false;
    }
  }

  Future<({bool liked, int likesCount})?> toggleVibeReelLike({
    required String reelId,
    required bool like,
  }) async {
    final client = _client;
    if (client == null || currentUserId == null || !_isValidUuid(reelId)) {
      return null;
    }
    try {
      final response = await client.rpc(
        'toggle_vyom_reel_like_v1',
        params: {'p_reel_id': reelId, 'p_liked': like},
      );
      if (response is! Map ||
          response['liked'] is! bool ||
          response['likes_count'] is! num) {
        throw StateError('Vibe like response was invalid.');
      }
      return (
        liked: response['liked'] as bool,
        likesCount: (response['likes_count'] as num).toInt(),
      );
    } catch (error) {
      debugPrint('Error toggling Vibe reel like: $error');
      return null;
    }
  }

  /// Fetch IDs of posts liked by current user.
  Future<Set<String>> fetchLikedPostIds() async {
    final client = _client;
    final myId = currentUserId;
    if (myId == null) return {};
    final local = await _getLocalIdSet('vyom_liked_posts_$myId');
    if (client == null) return local;
    final likedReelIds = <String>{};
    try {
      final commRows = await client
          .from('community_post_likes')
          .select('post_id')
          .eq('user_id', myId);
      for (final r in (commRows as List)) {
        final pid = (r as Map<String, dynamic>)['post_id']?.toString() ?? '';
        if (_isValidUuid(pid)) {
          likedReelIds.add(pid);
          likedReelIds.add('comm_$pid');
        }
      }
    } catch (error) {
      debugPrint('Could not fetch community post likes: $error');
    }
    try {
      final bargRows = await client
          .from('barg_vyom_post_likes')
          .select('barg_post_id')
          .eq('barg_user_id', myId);
      for (final r in (bargRows as List)) {
        final bid =
            (r as Map<String, dynamic>)['barg_post_id']?.toString() ?? '';
        if (bid.isNotEmpty) likedReelIds.add('barg_$bid');
      }
    } catch (error) {
      debugPrint('Could not fetch barg post likes: $error');
    }
    try {
      final reelRows = await client
          .from('vyom_reel_likes')
          .select('reel_id')
          .eq('user_id', myId);
      for (final row in (reelRows as List)) {
        final rid = (row as Map<String, dynamic>)['reel_id']?.toString() ?? '';
        if (_isValidUuid(rid)) {
          likedReelIds.add(rid);
          likedReelIds.add('reel_$rid');
        }
      }
    } catch (error) {
      debugPrint('Could not fetch Vibe reel likes: $error');
    }
    return {...local, ...likedReelIds};
  }

  /// Toggle persistent post bookmark/save for any Explore/Community/Reel/BARG post.
  Future<bool> togglePostBookmark(String postId, bool save) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null || postId.isEmpty) return false;
    try {
      if (postId.startsWith('reel_')) {
        final reelId = postId.substring(5);
        if (_isValidUuid(reelId)) {
          if (save) {
            await client.from('vyom_reel_saves').upsert({
              'reel_id': reelId,
              'user_id': myId,
            }, onConflict: 'reel_id,user_id');
          } else {
            await client
                .from('vyom_reel_saves')
                .delete()
                .eq('reel_id', reelId)
                .eq('user_id', myId);
          }
          await _setLocalIdMembership('vyom_saved_posts_$myId', postId, save);
          return true;
        }
      }

      final cleanId = postId.startsWith('comm_') ? postId.substring(5) : postId;
      try {
        if (save) {
          await client.from('explore_saved_posts').upsert({
            'user_id': myId,
            'post_id': cleanId,
          }, onConflict: 'user_id,post_id');
        } else {
          await client
              .from('explore_saved_posts')
              .delete()
              .eq('user_id', myId)
              .eq('post_id', cleanId);
        }
      } on PostgrestException catch (e) {
        if (e.code != '22P02') rethrow;
        // post_id column is uuid on DB and postId is non-UUID (e.g. barg_*): persist locally.
      }
      await _setLocalIdMembership('vyom_saved_posts_$myId', postId, save);
      return true;
    } catch (e) {
      debugPrint('Error toggling post bookmark: $e');
      return false;
    }
  }

  /// Fetch IDs of posts bookmarked/saved by current user.
  Future<Set<String>> fetchSavedPostIds() async {
    final client = _client;
    final myId = currentUserId;
    if (myId == null) return {};
    final local = await _getLocalIdSet('vyom_saved_posts_$myId');
    if (client == null) return local;
    final remote = <String>{};
    try {
      final rows = await client
          .from('explore_saved_posts')
          .select('post_id')
          .eq('user_id', myId);
      for (final r in (rows as List)) {
        final pid = (r as Map<String, dynamic>)['post_id']?.toString() ?? '';
        if (pid.isNotEmpty) {
          remote.add(pid);
          if (_isValidUuid(pid)) remote.add('comm_$pid');
        }
      }
    } catch (e) {
      debugPrint('Error fetching explore_saved_posts: $e');
    }
    try {
      final reelRows = await client
          .from('vyom_reel_saves')
          .select('reel_id')
          .eq('user_id', myId);
      for (final r in (reelRows as List)) {
        final rid = (r as Map<String, dynamic>)['reel_id']?.toString() ?? '';
        if (_isValidUuid(rid)) {
          remote.add(rid);
          remote.add('reel_$rid');
        }
      }
    } catch (e) {
      debugPrint('Error fetching vyom_reel_saves: $e');
    }
    return {...local, ...remote};
  }

  Future<Set<String>> _getLocalIdSet(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getStringList(key) ?? const <String>[]).toSet();
    } catch (_) {
      return {};
    }
  }

  Future<void> _setLocalIdMembership(String key, String id, bool add) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = (prefs.getStringList(key) ?? const <String>[]).toSet();
      if (add) {
        current.add(id);
      } else {
        current.remove(id);
      }
      await prefs.setStringList(key, current.toList());
    } catch (error) {
      AppLogger.log(
        'user_follows fallback upsert skipped (${error.runtimeType}).',
      );
    }
  }

  /// Fetch combined comments for an Explore post (from `barg_comments`, `vyom_reel_comments`, and `community_post_comments`).
  Future<List<Map<String, dynamic>>> fetchExploreComments(String postId) async {
    final client = _client;
    final List<Map<String, dynamic>> out = [];
    if (postId.startsWith('barg_')) {
      final rawId = postId.substring(5);
      final barg = await fetchBargComments(rawId, limit: 30);
      for (final c in barg) {
        final fullName = c['barg_author_full_name']?.toString().trim() ?? '';
        final uname = c['barg_author_username']?.toString().trim() ?? 'User';
        out.add({
          'author_name': fullName.isNotEmpty ? fullName : '@$uname',
          'content': c['barg_text']?.toString() ?? '',
        });
      }
      if (client != null && rawId.isNotEmpty) {
        try {
          final rows = await client
              .from('barg_vyom_post_comments')
              .select('barg_user_id,barg_text,barg_created_at')
              .eq('barg_post_id', rawId)
              .order('barg_created_at', ascending: true);
          for (final r in (rows as List)) {
            final m = Map<String, dynamic>.from(r as Map);
            out.add({
              'author_name': 'VYOM Member',
              'content': m['barg_text']?.toString() ?? '',
            });
          }
        } catch (e) {
          debugPrint('Error fetching barg_vyom_post_comments: $e');
        }
      }
    } else if (postId.startsWith('reel_')) {
      final reelUuid = postId.substring(5);
      if (client != null && _isValidUuid(reelUuid)) {
        try {
          final rows = await client
              .from('vyom_reel_comments')
              .select('user_id,body,created_at')
              .eq('reel_id', reelUuid)
              .order('created_at', ascending: true);
          final list = List<Map<String, dynamic>>.from(rows as List);
          final uids = list
              .map((r) => r['user_id']?.toString() ?? '')
              .where(_isValidUuid)
              .toSet()
              .toList();
          final profiles = uids.isEmpty
              ? const <ProfileModel>[]
              : await _resolveProfilesByIds(uids);
          final byId = {for (final p in profiles) p.id: p.name};
          for (final r in list) {
            final uid = r['user_id']?.toString() ?? '';
            out.add({
              'author_name': byId[uid] ?? 'VYOM Member',
              'content': r['body']?.toString() ?? '',
            });
          }
        } catch (e) {
          debugPrint('Error fetching vyom_reel_comments: $e');
        }
      }
    } else {
      final cleanId = postId.startsWith('comm_') ? postId.substring(5) : postId;
      final appComments = await fetchPostComments(cleanId);
      for (final c in appComments) {
        out.add({
          'author_name': c['author_name']?.toString() ?? 'VYOM Member',
          'content': c['content']?.toString() ?? '',
        });
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw =
          prefs.getStringList('vyom_post_comments_$postId') ?? const <String>[];
      for (final item in raw) {
        final decoded = jsonDecode(item);
        if (decoded is Map<String, dynamic>) {
          out.add({
            'author_name': decoded['author_name']?.toString() ?? 'VYOM Member',
            'content': decoded['content']?.toString() ?? '',
          });
        }
      }
    } catch (error) {
      AppLogger.log('local comments load skipped (${error.runtimeType}).');
    }
    return out;
  }

  /// Add a comment to any Explore post (`community_posts`, `vyom_reels`, or `barg_posts`).
  Future<bool> addExploreComment(String postId, String content) async {
    final client = _client;
    final myId = currentUserId;
    final trimmed = content.trim();
    if (trimmed.isEmpty) return false;

    if (postId.startsWith('reel_')) {
      final reelUuid = postId.substring(5);
      if (client != null && myId != null && _isValidUuid(reelUuid)) {
        try {
          await client.from('vyom_reel_comments').insert({
            'reel_id': reelUuid,
            'user_id': myId,
            'body': trimmed,
          });
          return true;
        } catch (e) {
          debugPrint('Error inserting vyom_reel_comments: $e');
        }
      }
    } else if (postId.startsWith('barg_')) {
      final bargPostId = postId.substring(5);
      if (client != null && myId != null && bargPostId.isNotEmpty) {
        try {
          await client.from('barg_vyom_post_comments').insert({
            'barg_post_id': bargPostId,
            'barg_user_id': myId,
            'barg_text': trimmed,
          });
          return true;
        } catch (e) {
          debugPrint('Error inserting barg_vyom_post_comments: $e');
        }
      }
    } else {
      final cleanId = postId.startsWith('comm_') ? postId.substring(5) : postId;
      if (_isValidUuid(cleanId)) {
        final ok = await addPostComment(cleanId, trimmed);
        if (ok) return true;
      }
    }

    final myName = await _myDisplayName();
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'vyom_post_comments_$postId';
      final raw = prefs.getStringList(key) ?? const <String>[];
      final updated = [
        ...raw,
        jsonEncode({
          'author_name': myName,
          'content': trimmed,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        }),
      ];
      await prefs.setStringList(key, updated);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchVibeReelComments(
    String reelId,
  ) async {
    final client = _client;
    if (client == null || !_isValidUuid(reelId)) return [];
    try {
      final response = await client.rpc(
        'fetch_vyom_reel_comments_v1',
        params: {'p_reel_id': reelId},
      );
      if (response is! List) {
        throw StateError('Vibe comment response was invalid.');
      }
      return List<Map<String, dynamic>>.from(response);
    } catch (error) {
      debugPrint('Error fetching Vibe reel comments: $error');
      return [];
    }
  }

  Future<bool> addVibeReelComment(String reelId, String content) async {
    final client = _client;
    final trimmed = content.trim();
    if (client == null ||
        currentUserId == null ||
        !_isValidUuid(reelId) ||
        trimmed.isEmpty ||
        trimmed.length > 2000) {
      return false;
    }
    try {
      final response = await client.rpc(
        'create_vyom_reel_comment_v1',
        params: {'p_reel_id': reelId, 'p_content': trimmed},
      );
      return response is Map && response['id'] != null;
    } catch (error) {
      debugPrint('Error adding Vibe reel comment: $error');
      return false;
    }
  }

  /// Block [targetId] so their profile, posts, and messages are hidden.
  Future<bool> blockUser(String targetId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        targetId.isEmpty ||
        targetId == myId) {
      return false;
    }
    if (!_isValidUuid(targetId)) return false;
    try {
      final result = await client.rpc(
        'set_explore_user_control',
        params: {
          'p_target_user_id': targetId,
          'p_control': 'block',
          'p_enabled': true,
        },
      );
      if (result != true) return false;
      _setCachedFollow(myId, targetId, false);
      _notifyFollowStatsChanged();
      _notifyUserControlsChanged();
      _notifyConnectStateChanged();
      StorageMediaService.instance.notifyUserBlocked(targetId);
      return true;
    } catch (e) {
      debugPrint('Error blocking user: $e');
      return false;
    }
  }

  /// Unblock [targetId].
  Future<bool> unblockUser(String targetId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null || targetId.isEmpty) return false;
    if (!_isValidUuid(targetId)) return false;
    try {
      final result = await client.rpc(
        'set_explore_user_control',
        params: {
          'p_target_user_id': targetId,
          'p_control': 'block',
          'p_enabled': false,
        },
      );
      if (result != true) return false;
      _notifyUserControlsChanged();
      return true;
    } catch (e) {
      debugPrint('Error unblocking user: $e');
      return false;
    }
  }

  Future<List<ProfileModel>> fetchBlockedUsers() async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) {
      throw StateError('Sign in to load blocked accounts.');
    }
    try {
      final response = await client.rpc('fetch_blocked_profiles_v1');
      if (response is! List) {
        throw StateError('Blocked profile response was invalid.');
      }
      return response
          .map((row) => _profileFromMap(Map<String, dynamic>.from(row as Map)))
          .toList();
    } catch (error) {
      if (_isMissingRpcError(error)) {
        try {
          final rows = await client
              .from('explore_user_controls')
              .select('target_user_id')
              .eq('user_id', myId)
              .eq('control', 'block');
          final ids = (rows as List)
              .map(
                (r) =>
                    (r as Map<String, dynamic>)['target_user_id']?.toString() ??
                    '',
              )
              .where((id) => id.isNotEmpty)
              .toSet()
              .toList();
          return await _resolveProfilesByIds(ids);
        } catch (fallbackError) {
          debugPrint('Fallback fetchBlockedUsers error: $fallbackError');
          rethrow;
        }
      }
      debugPrint('Error fetching blocked users: $error');
      rethrow;
    }
  }

  Future<List<ProfileModel>> fetchMutedUsers() async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) {
      throw StateError('Sign in to load muted accounts.');
    }
    try {
      final response = await client.rpc('fetch_muted_profiles_v1');
      if (response is! List) {
        throw StateError('Muted profile response was invalid.');
      }
      return response
          .map((row) => _profileFromMap(Map<String, dynamic>.from(row as Map)))
          .toList();
    } catch (error) {
      if (_isMissingRpcError(error)) {
        try {
          final rows = await client
              .from('explore_user_controls')
              .select('target_user_id')
              .eq('user_id', myId)
              .eq('control', 'mute');
          final ids = (rows as List)
              .map(
                (r) =>
                    (r as Map<String, dynamic>)['target_user_id']?.toString() ??
                    '',
              )
              .where((id) => id.isNotEmpty)
              .toSet()
              .toList();
          return await _resolveProfilesByIds(ids);
        } catch (fallbackError) {
          debugPrint('Fallback fetchMutedUsers error: $fallbackError');
          rethrow;
        }
      }
      debugPrint('Error fetching muted users: $error');
      rethrow;
    }
  }

  /// Mute [targetId] so their posts are hidden from feeds.
  Future<bool> muteUser(String targetId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        targetId.isEmpty ||
        targetId == myId) {
      return false;
    }
    if (!_isValidUuid(targetId)) return false;
    try {
      final result = await client.rpc(
        'set_explore_user_control',
        params: {
          'p_target_user_id': targetId,
          'p_control': 'mute',
          'p_enabled': true,
        },
      );
      if (result != true) return false;
      _notifyUserControlsChanged();
      return result == true;
    } catch (e) {
      debugPrint('Error muting user: $e');
      return false;
    }
  }

  Future<bool> unmuteUser(String targetId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        targetId.isEmpty ||
        targetId == myId ||
        !isFollowableUserId(targetId)) {
      return false;
    }
    try {
      final result = await client.rpc(
        'set_explore_user_control',
        params: {
          'p_target_user_id': targetId,
          'p_control': 'mute',
          'p_enabled': false,
        },
      );
      if (result != true) return false;
      _notifyUserControlsChanged();
      return true;
    } catch (error) {
      debugPrint('Error unmuting user: $error');
      return false;
    }
  }

  /// Fetch all blocked and muted user/creator IDs for current user.
  Future<Set<String>> fetchBlockedAndMutedIds() async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) return {};
    try {
      final rows = await client
          .from('explore_user_controls')
          .select('target_user_id')
          .eq('user_id', myId);
      return (rows as List)
          .map(
            (r) =>
                (r as Map<String, dynamic>)['target_user_id']?.toString() ?? '',
          )
          .where((id) => id.isNotEmpty)
          .toSet();
    } catch (error) {
      debugPrint('Error fetching blocked and muted users: $error');
      rethrow;
    }
  }

  /// Delete one of the current user's own messages from `public.messages`.
  Future<bool> deleteMessage(String messageId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null || messageId.isEmpty) return false;
    try {
      final deleted = await client
          .from('messages')
          .delete()
          .eq('id', messageId)
          .eq('sender_id', myId)
          .select('id');
      return (deleted as List).isNotEmpty;
    } catch (e) {
      debugPrint('Error deleting message: $e');
      return false;
    }
  }

  /// Fetch saved/bookmarked posts for the current user across community, reels, and BARG.
  Future<List<Map<String, dynamic>>> fetchSavedPostsPreview() async {
    final savedIds = await fetchSavedPostIds();
    if (savedIds.isEmpty) return [];
    try {
      final results = await Future.wait([
        fetchCommunityPosts(),
        fetchVyomReels(),
        fetchBargPosts(limit: 100),
      ]);
      final List<Map<String, dynamic>> out = [];
      for (final c in results[0]) {
        final id = 'comm_${c['id']}';
        if (!savedIds.contains(id)) continue;
        out.add({
          'id': id,
          'title': c['title']?.toString() ?? c['content']?.toString() ?? 'Post',
          'image':
              c['media_object_key']?.toString() ??
              c['media_url']?.toString() ??
              '',
          'isVideo': (c['media_type']?.toString().toLowerCase() == 'video')
              ? '1'
              : '0',
        });
      }
      for (final r in results[1]) {
        final id = 'reel_${r['id']}';
        if (!savedIds.contains(id)) continue;
        out.add({
          'id': id,
          'title':
              r['caption']?.toString() ?? r['prompt']?.toString() ?? 'Reel',
          'image':
              r['thumbnail_url']?.toString() ??
              r['video_url']?.toString() ??
              '',
          'isVideo': '1',
        });
      }
      for (final b in results[2]) {
        final id = 'barg_${b['barg_id']}';
        if (!savedIds.contains(id)) continue;
        final media = extractBargMedia(b);
        out.add({
          'id': id,
          'title': b['barg_caption']?.toString() ?? 'Saved Post',
          'image': media.imageUrl ?? media.videoUrl ?? '',
          'isVideo': media.videoUrl != null ? '1' : '0',
        });
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  /// Fetch current user's own uploaded community posts & reels.
  Future<List<Map<String, dynamic>>> fetchMyPosts() async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) return [];
    try {
      final results = await Future.wait([
        client
            .from('community_posts')
            .select()
            .eq('user_id', myId)
            .order('created_at', ascending: false),
        client
            .from('vyom_reels')
            .select()
            .eq('user_id', myId)
            .order('created_at', ascending: false),
      ]);
      final List<Map<String, dynamic>> out = [];
      for (final p in (results[0] as List)) {
        final m = Map<String, dynamic>.from(p as Map);
        final mediaRef =
            (m['media_object_key'] ?? m['media_url'])?.toString().trim() ?? '';
        final mediaType = m['media_type']?.toString().toLowerCase() ?? '';
        final isVideo =
            mediaRef.isNotEmpty &&
            (mediaType == 'video' || mediaType.startsWith('video/'));
        out.add({
          'id': m['id']?.toString() ?? '',
          'title': m['title']?.toString() ?? m['content']?.toString() ?? 'Post',
          'content': m['content']?.toString() ?? '',
          'image': isVideo ? '' : mediaRef,
          'videoUrl': isVideo ? mediaRef : '',
          'isVideo': isVideo ? '1' : '0',
          'createdAt': m['created_at']?.toString() ?? '',
          'isPrivate': (m['is_private'] == true || m['visibility'] == 'private')
              ? '1'
              : '0',
        });
      }
      for (final r in (results[1] as List)) {
        final m = Map<String, dynamic>.from(r as Map);
        final videoRef =
            (m['object_key'] ?? m['video_url'])?.toString().trim() ?? '';
        final thumb = m['thumbnail_url']?.toString().trim() ?? '';
        out.add({
          'id': m['id']?.toString() ?? '',
          'title':
              m['caption']?.toString() ?? m['prompt']?.toString() ?? 'Reel',
          'content': m['caption']?.toString() ?? '',
          'image': thumb.isNotEmpty ? thumb : videoRef,
          'videoUrl': videoRef,
          'isVideo': '1',
          'createdAt': m['created_at']?.toString() ?? '',
          'isPrivate': (m['is_private'] == true || m['visibility'] == 'private')
              ? '1'
              : '0',
        });
      }
      out.sort((a, b) {
        final da = DateTime.tryParse(a['createdAt']?.toString() ?? '');
        final db = DateTime.tryParse(b['createdAt']?.toString() ?? '');
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return db.compareTo(da);
      });
      return out;
    } catch (e) {
      debugPrint('Error fetching my posts: $e');
      return [];
    }
  }

  /// Update one of the signed-in user's own posts (`community_posts` or `vyom_reels`).
  Future<bool> updateOwnPost({
    required String rawId,
    required bool isVideo,
    required String title,
    required String content,
  }) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null || rawId.isEmpty) return false;
    try {
      if (isVideo) {
        await client
            .from('vyom_reels')
            .update({
              'caption': content.trim().isNotEmpty
                  ? content.trim()
                  : title.trim(),
            })
            .eq('id', rawId)
            .eq('user_id', myId);
      } else {
        await client
            .from('community_posts')
            .update({'title': title.trim(), 'content': content.trim()})
            .eq('id', rawId)
            .eq('user_id', myId);
      }
      return true;
    } catch (e) {
      debugPrint('Error updating own post: $e');
      return false;
    }
  }

  /// Toggle privacy (`is_private` / `visibility`) on one of the user's own posts.
  Future<bool> setOwnPostPrivacy({
    required String rawId,
    required bool isVideo,
    required bool isPrivate,
  }) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null || rawId.isEmpty) return false;
    final table = isVideo ? 'vyom_reels' : 'community_posts';
    try {
      await client
          .from(table)
          .update({'is_private': isPrivate})
          .eq('id', rawId)
          .eq('user_id', myId);
      return true;
    } catch (_) {
      try {
        await client
            .from(table)
            .update({'visibility': isPrivate ? 'private' : 'public'})
            .eq('id', rawId)
            .eq('user_id', myId);
        return true;
      } catch (e) {
        debugPrint('Error updating post privacy: $e');
        return false;
      }
    }
  }

  /// Delete one of the signed-in user's own posts (`community_posts` or `vyom_reels`).
  Future<bool> deleteOwnPost({
    required String rawId,
    required bool isVideo,
  }) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null || rawId.isEmpty) return false;
    final table = isVideo ? 'vyom_reels' : 'community_posts';
    try {
      await client.from(table).delete().eq('id', rawId).eq('user_id', myId);
      return true;
    } catch (e) {
      debugPrint('Error deleting own post: $e');
      return false;
    }
  }

  Future<List<ProfileModel>> _resolveProfilesByIds(List<String> ids) async {
    final client = _client;
    if (client == null || ids.isEmpty) return [];
    final realIds = ids.where((id) => !id.startsWith('barg_')).toList();
    final bargIds = ids
        .where((id) => id.startsWith('barg_'))
        .map((id) => id.substring(5))
        .toList();

    final List<ProfileModel> resolved = [];
    if (realIds.isNotEmpty) {
      try {
        final rows = await client
            .from('profiles')
            .select()
            .inFilter('id', realIds);
        for (final row in (rows as List)) {
          resolved.add(_profileFromMap(row as Map<String, dynamic>));
        }
      } catch (error) {
        AppLogger.log(
          'user_follows fallback upsert skipped (${error.runtimeType}).',
        );
      }
    }
    if (bargIds.isNotEmpty) {
      final bargRows = <Map<String, dynamic>>[];
      final numericIds = bargIds
          .where((id) => int.tryParse(id) != null)
          .toList();
      final otherIds = bargIds.where((id) => int.tryParse(id) == null).toList();
      if (numericIds.isNotEmpty) {
        try {
          final rows = await client
              .from('barg_profiles')
              .select()
              .inFilter('barg_id', numericIds);
          bargRows.addAll(List<Map<String, dynamic>>.from(rows as List));
        } catch (e) {
          debugPrint('Error resolving BARG profile IDs: $e');
        }
      }
      try {
        final rows = await client
            .from('barg_profiles')
            .select()
            .inFilter('barg_username', bargIds);
        bargRows.addAll(List<Map<String, dynamic>>.from(rows as List));
      } catch (e) {
        debugPrint('Error resolving BARG profile usernames: $e');
      }
      if (otherIds.isNotEmpty) {
        try {
          final rows = await client
              .from('barg_profiles')
              .select()
              .inFilter('barg_id', otherIds);
          bargRows.addAll(List<Map<String, dynamic>>.from(rows as List));
        } catch (e) {
          debugPrint('Error resolving non-numeric BARG profile IDs: $e');
        }
      }
      final resolvedBargRows = await _attachCanonicalProfileIds(
        client,
        bargRows,
      );
      final wantedIds = bargIds.toSet();
      final seenIds = <String>{};
      for (final row in resolvedBargRows) {
        final id = (row['barg_id'] ?? row['barg_username'])?.toString() ?? '';
        if (wantedIds.contains(id) && seenIds.add(id)) {
          resolved.add(bargProfileToModel(row));
        }
      }
    }
    return resolved;
  }

  /// Send message to Supabase `public.messages` and return the inserted row.
  Future<Map<String, dynamic>?> sendMessageReturningRow({
    required String conversationId,
    required String content,
    String? senderName,
    String? clientMessageId,
  }) async {
    final client = _client;
    final userId = currentUserId;
    final message = content.trim();
    if (client == null ||
        userId == null ||
        !_isValidUuid(conversationId) ||
        (clientMessageId != null && !_isValidUuid(clientMessageId)) ||
        message.isEmpty ||
        message.length > 5000) {
      return null;
    }

    try {
      if (clientMessageId != null) {
        final existing = await _findMessageByClientId(
          client,
          conversationId: conversationId,
          senderId: userId,
          clientMessageId: clientMessageId,
          expectedContent: message,
        );
        if (existing != null) return existing;
      }

      late final Map<String, dynamic> row;
      try {
        final payload = <String, dynamic>{
          'conversation_id': conversationId,
          'sender_id': userId,
          'sender_name': senderName ?? 'Me',
          'content': message,
          ...?(clientMessageId == null
              ? null
              : {'client_message_id': clientMessageId}),
        };
        final response = await client
            .from('messages')
            .insert(payload)
            .select()
            .single();
        row = Map<String, dynamic>.from(response);
      } on PostgrestException catch (error, stackTrace) {
        if (error.code == '42703' && clientMessageId != null) {
          final fallbackResponse = await client
              .from('messages')
              .insert({
                'conversation_id': conversationId,
                'sender_id': userId,
                'sender_name': senderName ?? 'Me',
                'content': message,
              })
              .select()
              .single();
          row = Map<String, dynamic>.from(fallbackResponse);
        } else {
          if (clientMessageId == null) rethrow;
          try {
            final reconciled = await _findMessageByClientId(
              client,
              conversationId: conversationId,
              senderId: userId,
              clientMessageId: clientMessageId,
              expectedContent: message,
            );
            if (reconciled != null) return reconciled;
          } catch (_) {
            Error.throwWithStackTrace(error, stackTrace);
          }
          if (_isDefiniteMessageInsertFailure(error)) return null;
          Error.throwWithStackTrace(error, stackTrace);
        }
      } catch (error, stackTrace) {
        if (clientMessageId == null) rethrow;
        try {
          final reconciled = await _findMessageByClientId(
            client,
            conversationId: conversationId,
            senderId: userId,
            clientMessageId: clientMessageId,
            expectedContent: message,
          );
          if (reconciled != null) return reconciled;
        } catch (_) {
          // A failed read cannot prove that the original insert did not commit.
          Error.throwWithStackTrace(error, stackTrace);
        }
        if (_isDefiniteMessageInsertFailure(error)) return null;
        Error.throwWithStackTrace(error, stackTrace);
      }

      // Best-effort notification to the recipient(s) in this conversation
      try {
        final parts = await client
            .from('conversation_participants')
            .select('user_id')
            .eq('conversation_id', conversationId);
        final myName = await _myDisplayName();
        final preview = message.length > 60
            ? '${message.substring(0, 60)}...'
            : message;
        for (final p in (parts as List)) {
          final recipientId = (p as Map)['user_id']?.toString() ?? '';
          if (recipientId.isNotEmpty && recipientId != userId) {
            await _notifyUser(
              recipientId: recipientId,
              baseType: 'message',
              title: 'New Message',
              body: '$myName sent you a message: "$preview"',
              actorId: userId,
              targetId: conversationId,
            );
          }
        }
      } catch (error) {
        AppLogger.log(
          'user_follows fallback upsert skipped (${error.runtimeType}).',
        );
      }

      return row;
    } catch (e, stackTrace) {
      if (clientMessageId != null) {
        Error.throwWithStackTrace(e, stackTrace);
      }
      debugPrint('Error sending message to Supabase: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> findMessageByClientMessageId({
    required String conversationId,
    required String clientMessageId,
    required String expectedContent,
  }) async {
    final client = _client;
    final senderId = currentUserId;
    if (client == null ||
        senderId == null ||
        !_isValidUuid(conversationId) ||
        !_isValidUuid(clientMessageId)) {
      throw StateError('Cannot reconcile this chat message right now.');
    }
    return _findMessageByClientId(
      client,
      conversationId: conversationId,
      senderId: senderId,
      clientMessageId: clientMessageId,
      expectedContent: expectedContent.trim(),
    );
  }

  Future<Map<String, dynamic>?> _findMessageByClientId(
    SupabaseClient client, {
    required String conversationId,
    required String senderId,
    required String clientMessageId,
    required String expectedContent,
  }) async {
    try {
      final response = await client
          .from('messages')
          .select()
          .eq('conversation_id', conversationId)
          .eq('sender_id', senderId)
          .eq('client_message_id', clientMessageId)
          .maybeSingle();
      if (response == null) return null;
      final row = Map<String, dynamic>.from(response);
      if (row['content']?.toString() != expectedContent) {
        throw StateError(
          'This chat send key is already bound to another message.',
        );
      }
      return row;
    } on PostgrestException catch (e) {
      if (e.code == '42703') return null;
      rethrow;
    }
  }

  bool _isDefiniteMessageInsertFailure(Object error) {
    // A PostgREST error is an explicit server rejection (the INSERT transaction
    // failed); transport/timeout/decoding errors remain ambiguous.
    return error is PostgrestException;
  }

  /// Send message to Supabase `public.messages`
  Future<bool> sendMessage({
    required String conversationId,
    required String content,
    String? senderName,
  }) async {
    final row = await sendMessageReturningRow(
      conversationId: conversationId,
      content: content,
      senderName: senderName,
    );
    return row != null;
  }

  /// Fetch initial messages for a conversation
  Future<List<Map<String, dynamic>>> fetchMessages(
    String conversationId,
  ) async {
    final client = _client;
    if (client == null || currentUserId == null) {
      throw StateError('Sign in to load this conversation.');
    }
    if (!_isValidUuid(conversationId)) {
      throw ArgumentError.value(conversationId, 'conversationId');
    }

    try {
      final response = await client
          .from('messages')
          .select()
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);

      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      debugPrint('Error fetching messages: $e');
      rethrow;
    }
  }

  /// Stream realtime messages for a conversation
  Stream<List<Map<String, dynamic>>> streamMessages(String conversationId) {
    final client = _client;
    if (client == null || currentUserId == null) {
      return Stream.error(StateError('Sign in to load this conversation.'));
    }
    if (!_isValidUuid(conversationId)) {
      return Stream.error(
        ArgumentError.value(conversationId, 'conversationId'),
      );
    }

    try {
      return client
          .from('messages')
          .stream(primaryKey: ['id'])
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);
    } catch (e) {
      debugPrint('Error establishing message stream: $e');
      return Stream.error(e);
    }
  }

  /// Subscribe to live Postgres changes on `messages` and `conversations`
  RealtimeChannel? subscribeToChatsLive(
    VoidCallback onChanged, {
    void Function(bool connected)? onConnectionChanged,
  }) {
    final client = _client;
    if (client == null) return null;
    try {
      final uid = currentUserId;
      var channel = client
          .channel('vyom_chats_live_${DateTime.now().millisecondsSinceEpoch}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'messages',
            callback: (_) => onChanged(),
          );
      if (uid != null && uid.isNotEmpty) {
        channel = channel
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'conversations',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'participant_a',
                value: uid,
              ),
              callback: (_) => onChanged(),
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'conversations',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'participant_b',
                value: uid,
              ),
              callback: (_) => onChanged(),
            );
      } else {
        channel = channel.onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'conversations',
          callback: (_) => onChanged(),
        );
      }
      return channel.subscribe((status, _) {
        onConnectionChanged?.call(status == RealtimeSubscribeStatus.subscribed);
      });
    } catch (e) {
      debugPrint('Error subscribing to live chats: $e');
      return null;
    }
  }

  /// Add Date Journal entry
  Future<bool> addDateJournal({
    required String partnerName,
    required String dateText,
    required String venue,
    required String notes,
    int rating = 5,
  }) async {
    final client = _client;
    if (client == null) return false;

    try {
      final userId = AuthService.instance.currentUser?.id;
      await client.from('date_journals').insert({
        'user_id': userId,
        'partner_name': partnerName,
        'date_text': dateText,
        'venue': venue,
        'notes': notes,
        'rating': rating,
      });
      return true;
    } catch (e) {
      debugPrint('Error adding date journal: $e');
      return false;
    }
  }

  /// Fetch Date Journals
  Future<List<Map<String, dynamic>>> fetchDateJournals() async {
    final client = _client;
    if (client == null) return [];

    try {
      final response = await client
          .from('date_journals')
          .select()
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      debugPrint('Error fetching date journals: $e');
      return [];
    }
  }

  /// Add Travel Destination
  Future<bool> addTravelDestination({
    required String city,
    required String season,
    required String highlights,
    String syncWith = '',
    bool isMutual = false,
  }) async {
    final client = _client;
    if (client == null) return false;

    try {
      final userId = AuthService.instance.currentUser?.id;
      await client.from('travel_wishlists').insert({
        'user_id': userId,
        'city': city,
        'season': season,
        'highlights': highlights,
        'sync_with': syncWith,
        'is_mutual': isMutual,
      });
      return true;
    } catch (e) {
      debugPrint('Error adding travel destination: $e');
      return false;
    }
  }

  /// Fetch Travel Wishlist
  Future<List<Map<String, dynamic>>> fetchTravelWishlists() async {
    final client = _client;
    if (client == null) return [];

    try {
      final response = await client
          .from('travel_wishlists')
          .select()
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      debugPrint('Error fetching travel wishlists: $e');
      return [];
    }
  }

  /// Update current user profile in Supabase `public.profiles`
  Future<bool> setIncognitoMode(bool enabled) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;

    try {
      final rows = await client
          .from('profiles')
          .update({
            'is_incognito': enabled,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', user.id)
          .select('id');
      return (rows as List).isNotEmpty;
    } catch (error) {
      debugPrint('Error saving incognito mode: $error');
      return false;
    }
  }

  /// Check whether [rawUsername] is valid and unique across VYOM & legacy BARG profiles.
  Future<bool> isUsernameAvailable(String rawUsername) async {
    final clean = rawUsername
        .trim()
        .replaceFirst(RegExp(r'^@+'), '')
        .toLowerCase();
    if (!RegExp(r'^[a-z0-9._]{3,30}$').hasMatch(clean)) return false;
    const reserved = {
      'admin',
      'vyom',
      'user',
      'test',
      'support',
      'root',
      'helpdesk',
    };
    if (reserved.contains(clean)) return false;

    final client = _client;
    if (client == null) return false;
    try {
      final res = await client.rpc(
        'check_username_available_v1',
        params: {'p_username': clean},
      );
      return res == true;
    } on PostgrestException catch (_) {
      final myId = currentUserId;
      try {
        var query = client.from('profiles').select('id');
        if (myId != null) query = query.neq('id', myId);
        List<dynamic> matches;
        try {
          matches = await query
              .or('username.ilike.$clean,barg_username.ilike.$clean')
              .limit(1);
        } on PostgrestException catch (colErr) {
          if (colErr.code != '42703') rethrow;
          matches = await query.ilike('barg_username', clean).limit(1);
        }
        if (matches.isNotEmpty) return false;
        final bargMatches = await client
            .from('barg_profiles')
            .select('barg_id')
            .ilike('barg_username', clean)
            .limit(1);
        return (bargMatches as List).isEmpty;
      } catch (e) {
        debugPrint('Username availability fallback check failed: $e');
        return false;
      }
    } catch (e) {
      debugPrint('Username availability check failed: $e');
      return false;
    }
  }

  /// Builds the client-safe `public.profiles` update payload.
  /// Never includes server-managed `profile_field_sources` (guarded by
  /// `reject_client_profile_source_write` trigger).
  static Map<String, dynamic> buildPublicProfileUpdatePayload({
    required String? email,
    required String fullName,
    String? username,
    required int age,
    required String profession,
    required String location,
    required String bio,
    String? company,
    String? avatarUrl,
    bool clearAvatar = false,
    String? coverUrl,
    bool clearCover = false,
    List<String>? tags,
    String? archetype,
    String? instagramId,
    bool? isPrivate,
  }) {
    final safeName = fullName.trim().isNotEmpty
        ? fullName.trim()
        : (email?.split('@').first ?? 'VYOM Member');
    final firstName = safeName.split(RegExp(r'\s+')).first;
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;
    final hasCover = coverUrl != null && coverUrl.isNotEmpty;
    final cleanInsta = instagramId?.trim().replaceFirst(RegExp(r'^@+'), '');
    final cleanUsername = username
        ?.trim()
        .replaceFirst(RegExp(r'^@+'), '')
        .toLowerCase();
    return <String, dynamic>{
      'email': email,
      if (cleanUsername != null && cleanUsername.isNotEmpty)
        'username': cleanUsername,
      'full_name': safeName,
      'first_name': firstName,
      'age': age,
      'profile_type': 'real_user',
      'profession': profession.trim(),
      'company': company ?? 'Studio Vyom',
      'location': location.trim(),
      'city': location.trim(),
      'bio': bio.trim(),
      'is_incognito': false,
      'is_private': age < 18 ? true : (isPrivate ?? false),
      if (clearAvatar)
        'avatar_url': null
      else if (hasAvatar)
        'avatar_url': avatarUrl,
      if (clearAvatar)
        'avatar_urls': <String>[]
      else if (hasAvatar)
        'avatar_urls': [avatarUrl],
      if (clearCover)
        'cover_url': null
      else if (hasCover)
        'cover_url': coverUrl,
      'tags': ?tags,
      'archetype': ?archetype,
      if (instagramId != null)
        'instagram_id': (cleanInsta == null || cleanInsta.isEmpty)
            ? null
            : cleanInsta,
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  /// Update current user profile in Supabase `public.profiles`
  Future<bool> updateUserProfile({
    required String fullName,
    String? username,
    required int age,
    required String profession,
    required String location,
    required String bio,
    String? company,
    String? avatarUrl,
    bool clearAvatar = false,
    String? coverUrl,
    bool clearCover = false,
    List<String>? tags,
    String? archetype,
    String? instagramId,
    bool? isPrivate,
  }) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;

    try {
      final payload = buildPublicProfileUpdatePayload(
        email: user.email,
        fullName: fullName,
        username: username,
        age: age,
        profession: profession,
        location: location,
        bio: bio,
        company: company,
        avatarUrl: avatarUrl,
        clearAvatar: clearAvatar,
        coverUrl: coverUrl,
        clearCover: clearCover,
        tags: tags,
        archetype: archetype,
        instagramId: instagramId,
        isPrivate: isPrivate,
      );
      try {
        final updated = await client
            .from('profiles')
            .update(payload)
            .eq('id', user.id)
            .select('id');
        if ((updated as List).isEmpty) {
          await client.from('profiles').upsert({'id': user.id, ...payload});
        }
      } on PostgrestException catch (e) {
        if (e.code != '42703' && e.code != 'PGRST204') rethrow;
        final fallbackPayload = Map<String, dynamic>.from(payload)
          ..remove('username')
          ..remove('profile_type');
        final updated = await client
            .from('profiles')
            .update(fallbackPayload)
            .eq('id', user.id)
            .select('id');
        if ((updated as List).isEmpty) {
          await client.from('profiles').upsert({
            'id': user.id,
            ...fallbackPayload,
          });
        }
      }
      return true;
    } catch (e) {
      debugPrint('Error updating user profile: $e');
      return false;
    }
  }

  /// Fetch current signed-in user profile from Supabase
  Future<Map<String, dynamic>?> fetchCurrentProfile() async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return null;

    try {
      final response = await client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      return response;
    } catch (e) {
      debugPrint('Error fetching current profile: $e');
      return null;
    }
  }

  /// Check if the current user has completed their profile setup
  Future<bool> isProfileComplete() async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;

    try {
      final progress = await client
          .from('onboarding_progress')
          .select('completion_status')
          .eq('user_id', user.id)
          .maybeSingle();
      if (progress?['completion_status']?.toString() == 'completed') {
        return true;
      }
    } catch (error) {
      debugPrint('Could not read onboarding completion status: $error');
    }

    final profile = await fetchCurrentProfile();
    if (profile == null) return false;
    final fullName = profile['full_name']?.toString() ?? '';
    final bio = profile['bio']?.toString() ?? '';
    return fullName.trim().isNotEmpty && bio.trim().isNotEmpty;
  }

  List<Map<String, dynamic>>? _cachedCommunityPosts;
  DateTime? _cachedCommunityPostsAt;

  /// Fetch community posts created by a specific user (includes circle/connection posts allowed by RLS).
  Future<List<Map<String, dynamic>>> fetchUserCommunityPosts(
    String userId,
  ) async {
    final client = _client;
    final cleanId = userId.trim();
    if (client == null || currentUserId == null || cleanId.isEmpty) return [];
    try {
      final response = await client
          .from('community_posts')
          .select('*,community_polls(*)')
          .eq('user_id', cleanId)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      debugPrint('Error fetching user community posts ($cleanId): $e');
      return [];
    }
  }

  /// Fetch Vibe reels created by a specific user.
  Future<List<Map<String, dynamic>>> fetchUserVyomReels(String userId) async {
    final client = _client;
    final cleanId = userId.trim();
    if (client == null || currentUserId == null || cleanId.isEmpty) return [];
    try {
      final response = await client
          .from('vyom_reels')
          .select()
          .eq('user_id', cleanId)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      debugPrint('Error fetching user vyom_reels ($cleanId): $e');
      return [];
    }
  }

  /// Fetch community circle posts (with 45s in-memory cache for main feed).
  Future<List<Map<String, dynamic>>> fetchCommunityPosts({
    String? circleName,
    String? communityId,
    bool forceRefresh = false,
    int? pageSize,
    int pageOffset = 0,
  }) async {
    final client = _client;
    if (client == null || currentUserId == null || pageOffset < 0) return [];
    if (pageSize != null && pageSize <= 0) return [];

    final isMainFeed =
        (circleName == null || circleName.isEmpty) &&
        (communityId == null || communityId.isEmpty);
    if (isMainFeed &&
        !forceRefresh &&
        pageSize == null &&
        pageOffset == 0 &&
        _cachedCommunityPosts != null &&
        _cachedCommunityPostsAt != null &&
        DateTime.now().difference(_cachedCommunityPostsAt!) <
            const Duration(seconds: 45)) {
      return List<Map<String, dynamic>>.from(_cachedCommunityPosts!);
    }

    try {
      var query = client.from('community_posts').select('*,community_polls(*)');
      if (isMainFeed) {
        query = query
            .eq('visibility', 'public')
            .isFilter('community_id', null)
            .eq('is_private', false);
      } else if (communityId != null && communityId.isNotEmpty) {
        query = query.eq('community_id', communityId);
        query = query.eq('visibility', 'circle');
      } else if (circleName != null && circleName.isNotEmpty) {
        query = query.eq('circle_name', circleName);
        query = query.eq('visibility', 'circle');
      }
      final orderedQuery = query.order('created_at', ascending: false);
      final response = pageSize == null
          ? await orderedQuery
          : await orderedQuery.range(pageOffset, pageOffset + pageSize - 1);
      final rows = List<Map<String, dynamic>>.from(response as List);
      final myId = currentUserId;
      final memberships = isMainFeed
          ? <Map<String, dynamic>>[]
          : await fetchMyCommunities();
      final joinedIds = memberships
          .map((community) => community['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
      final visibleRows = isMainFeed
          ? CommunityPostFeedFilter.publicExplorePage(rows)
          : rows.where((row) {
              final rowCommunityId = row['community_id']?.toString() ?? '';
              if (rowCommunityId.isEmpty ||
                  (circleName != null &&
                      circleName.isNotEmpty &&
                      row['circle_name']?.toString() != circleName)) {
                return false;
              }
              return CommunityPostFeedFilter.isAuthorizedCirclePost(
                row,
                communityId: communityId == null || communityId.isEmpty
                    ? rowCommunityId
                    : communityId,
                isMember: joinedIds.contains(rowCommunityId),
                currentUserId: myId,
              );
            }).toList();

      final postIds = visibleRows
          .map((row) => row['id']?.toString() ?? '')
          .where(_isValidUuid)
          .toList();
      final likedIds = <String>{};
      final metaResults = await Future.wait([
        (postIds.isNotEmpty && myId != null)
            ? client
                  .from('community_post_likes')
                  .select('post_id')
                  .eq('user_id', myId)
                  .inFilter('post_id', postIds)
            : Future.value(const <dynamic>[]),
        fetchSavedPostIds(),
      ]);
      final likes = metaResults[0] as List;
      likedIds.addAll(
        likes
            .map(
              (row) =>
                  (row as Map<String, dynamic>)['post_id']?.toString() ?? '',
            )
            .where((id) => id.isNotEmpty),
      );
      final savedIds = metaResults[1] as Set<String>;
      for (final row in visibleRows) {
        final postId = row['id']?.toString() ?? '';
        row['is_liked'] = likedIds.contains(postId);
        row['is_bookmarked'] = savedIds.contains(postId);

        final relatedPoll = row['community_polls'];
        final poll = relatedPoll is List
            ? (relatedPoll.isEmpty
                  ? null
                  : Map<String, dynamic>.from(relatedPoll.first as Map))
            : relatedPoll is Map
            ? Map<String, dynamic>.from(relatedPoll)
            : null;
        if (poll == null) continue;

        row['poll_id'] = poll['id']?.toString();
        final rawOptions = poll['options'];
        var options = rawOptions is List
            ? rawOptions
                  .map(
                    (option) => <String, dynamic>{
                      'text': option.toString(),
                      'votes': 0,
                    },
                  )
                  .toList()
            : <Map<String, dynamic>>[];
        final communityId = poll['community_id']?.toString() ?? '';
        row['can_vote'] =
            joinedIds.contains(communityId) &&
            (DateTime.tryParse(poll['ends_at']?.toString() ?? '')
                    ?.isAfter(DateTime.now()) ??
                false);
        row['show_poll_results'] = false;

        if (joinedIds.contains(communityId)) {
          try {
            final result = await client.rpc(
              'get_community_poll_results',
              params: {'p_poll_id': poll['id']},
            );
            if (result is! Map || result['options'] is! List) {
              throw const FormatException(
                'Community poll results response was invalid.',
              );
            }
            final resultMap = Map<String, dynamic>.from(result);
            final resultOptions = resultMap['options'] as List;
            options = resultOptions
                .map(
                  (option) => <String, dynamic>{
                    'text': (option as Map)['label']?.toString() ?? '',
                    'votes': (option['votes'] as num?)?.toInt() ?? 0,
                  },
                )
                .toList();
            final myVotes = resultMap['my_vote'];
            row['user_voted_index'] = myVotes is List && myVotes.isNotEmpty
                ? (myVotes.first as num).toInt()
                : null;
            row['show_poll_results'] = true;
          } catch (error) {
            debugPrint(
              'get_community_poll_results backend dependency failed: $error',
            );
            row['poll_results_error'] =
                'Poll results are unavailable. Please try again later.';
          }
        }
        row['poll_options'] = options;
      }

      if (isMainFeed && pageSize == null && pageOffset == 0) {
        _cachedCommunityPosts = visibleRows;
        _cachedCommunityPostsAt = DateTime.now();
      }
      return visibleRows;
    } catch (e) {
      debugPrint('Error fetching community posts: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> fetchNearbyCommunityPosts({
    double radiusKm = 50,
    int limit = 100,
  }) async {
    final client = _client;
    if (client == null || currentUserId == null) return [];

    try {
      final response = await client.rpc(
        'nearby_community_posts_v1',
        params: {'p_radius_km': radiusKm, 'p_limit': limit},
      );
      final nearbyPosts = List<Map<String, dynamic>>.from(response as List)
          .map((row) {
            final post = Map<String, dynamic>.from(row['post'] as Map);
            final distanceKm = (row['distance_km'] as num?)?.toDouble();
            if (distanceKm != null) post['distance_km'] = distanceKm;
            return post;
          })
          .toList();
      final publicNearbyPosts = CommunityPostFeedFilter.publicExplorePage(
        nearbyPosts,
      );
      if (publicNearbyPosts.isNotEmpty) return publicNearbyPosts;
      return await fetchCommunityPosts();
    } catch (error) {
      debugPrint(
        'Nearby community query unavailable; using the standard community feed: $error',
      );
      return fetchCommunityPosts();
    }
  }

  /// Fetch the current user's saved coordinates from `vyom_user_locations`.
  Future<({double latitude, double longitude})?>
  fetchSavedDiscoveryLocation() =>
      NearbyDiscoveryRepository(clientProvider: () => _client)
          .fetchSavedDiscoveryLocation(currentUserId);

  Future<bool> updateDiscoveryLocation({
    required double latitude,
    required double longitude,
  }) => NearbyDiscoveryRepository(clientProvider: () => _client)
      .updateDiscoveryLocation(
        userId: currentUserId,
        latitude: latitude,
        longitude: longitude,
      );

  Future<bool> clearDiscoveryLocation() =>
      NearbyDiscoveryRepository(clientProvider: () => _client)
          .clearDiscoveryLocation(currentUserId);

  String? lastCommunityPostError;

  /// Create a new community monograph post
  Future<bool> createCommunityPost({
    required String circleName,
    required String title,
    required String content,
    List<String> tags = const [],
    String? mediaUrl,
    String mediaType = 'image',
    String? communityId,
    String postType = 'conversation',
  }) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    const allowedPostTypes = {
      'thought',
      'vibe_check',
      'question',
      'experience',
      'hidden_talent',
      'activity_invitation',
      'perspective',
      'conversation',
    };
    final trimmedTitle = title.trim();
    final trimmedContent = content.trim();
    final hasMedia = mediaUrl != null && mediaUrl.isNotEmpty;
    final effectiveContent = trimmedContent.isNotEmpty
        ? trimmedContent
        : (hasMedia
              ? (trimmedTitle.isNotEmpty ? trimmedTitle : 'Shared a moment')
              : '');
    final effectiveTitle = trimmedTitle.isNotEmpty
        ? trimmedTitle
        : (effectiveContent.length <= 80
              ? effectiveContent
              : '${effectiveContent.substring(0, 77).trimRight()}...');
    if (client == null ||
        user == null ||
        effectiveTitle.length > 120 ||
        effectiveContent.isEmpty ||
        effectiveContent.length > 5000 ||
        !allowedPostTypes.contains(postType)) {
      lastCommunityPostError = client == null || user == null
          ? 'Please sign in to publish a post.'
          : 'Post content or title is invalid.';
      return false;
    }
    lastCommunityPostError = null;

    try {
      final profile = await fetchCurrentProfile();
      final authorName =
          (profile?['full_name']?.toString().trim().isNotEmpty == true)
          ? profile!['full_name'].toString().trim()
          : (user.email?.split('@').first ?? 'VYOM Member');
      final authorAvatar = profile?['avatar_url']?.toString();

      final payload = <String, dynamic>{
        'user_id': user.id,
        'author_name': authorName,
        'author_avatar': ?authorAvatar,
        'community_id': ?communityId,
        // Visibility is explicit so a nullable community_id cannot silently
        // change the feed semantics of a public Explore post.
        'visibility': communityId == null ? 'public' : 'circle',
        'circle_name': communityId == null ? 'Explore' : circleName,
        'title': effectiveTitle,
        'content': effectiveContent,
        'post_type': postType,
        if (hasMedia) ...{
          'media_object_key': mediaUrl,
          'media_type': mediaType,
        },
        'tags': tags,
      };
      try {
        await client.from('community_posts').insert(payload);
      } on PostgrestException catch (insertError) {
        final msg = insertError.message.toLowerCase();
        if (hasMedia &&
            (insertError.code == '42703' || insertError.code == 'PGRST204') &&
            msg.contains('media_object_key')) {
          final fallbackPayload = Map<String, dynamic>.from(payload)
            ..remove('media_object_key')
            ..['media_url'] = mediaUrl;
          await client.from('community_posts').insert(fallbackPayload);
        } else {
          rethrow;
        }
      }
      _cachedCommunityPosts = null;
      _cachedCommunityPostsAt = null;
      lastCommunityPostError = null;
      return true;
    } catch (e) {
      debugPrint('Error creating community post: $e');
      final msg = e.toString().toLowerCase();
      final ageStatus = await fetchMyAgeVerificationStatus();
      final needsDob = ageStatus?['needs_dob'] == true;
      final isVerified = ageStatus?['verified'] == true;
      final canSocialPost = ageStatus?['can_social_post'] == true;
      if (needsDob || (ageStatus != null && !isVerified)) {
        lastCommunityPostError = 'Please complete age eligibility verification in Onboarding before posting.';
      } else if (ageStatus != null && isVerified && !canSocialPost) {
        lastCommunityPostError = 'Teen Mode social posting requires verified parent/guardian consent.';
      } else if (msg.contains('community_member') ||
          msg.contains('row-level security') ||
          msg.contains('42501')) {
        lastCommunityPostError = communityId != null
            ? 'Join this Circle as an active member before posting.'
            : 'Your account could not be authorized to post. Please sign in again.';
      } else {
        lastCommunityPostError = 'Could not publish post. Please check your connection and try again.';
      }
      return false;
    }
  }

  Future<Map<String, dynamic>?> createCommunityPoll({
    required String communityId,
    required String question,
    required List<String> options,
    required DateTime endsAt,
  }) async {
    final client = _client;
    if (client == null ||
        !_isValidUuid(communityId) ||
        question.trim().isEmpty ||
        question.trim().length > 120 ||
        options.length < 2 ||
        options.length > 8 ||
        options.any(
          (option) => option.trim().isEmpty || option.trim().length > 120,
        ) ||
        !endsAt.isAfter(DateTime.now())) {
      return null;
    }

    try {
      final result = await client.rpc(
        'create_community_poll',
        params: {
          'p_community_id': communityId,
          'p_question': question.trim(),
          'p_options': options.map((option) => option.trim()).toList(),
          'p_ends_at': endsAt.toUtc().toIso8601String(),
        },
      );
      return result is Map ? Map<String, dynamic>.from(result) : null;
    } catch (error) {
      debugPrint('Error creating community poll: $error');
      return null;
    }
  }

  TrustSafetyRepository get _trustSafetyRepo => TrustSafetyRepository(
    clientProvider: () => _client,
    currentUserIdProvider: () => AuthService.instance.currentUser?.id,
  );

  /// Fetch trusted contacts for the current user.
  Future<List<Map<String, dynamic>>> fetchTrustedContacts() =>
      _trustSafetyRepo.fetchTrustedContacts();

  /// Add a trusted safety contact
  Future<bool> addTrustedContact({
    required String name,
    required String phone,
    required String relationship,
  }) => _trustSafetyRepo.addTrustedContact(
    name: name,
    phone: phone,
    relationship: relationship,
  );

  /// Remove one of the signed-in user's trusted contacts.
  Future<bool> removeTrustedContact(String contactId) =>
      _trustSafetyRepo.removeTrustedContact(contactId);

  /// Fetch Secret Crushes
  Future<List<Map<String, dynamic>>> fetchSecretCrushes() async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return [];

    try {
      final response = await client
          .from('secret_crushes')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      debugPrint('Error fetching secret crushes: $e');
      rethrow;
    }
  }

  /// Returns only reciprocal selections for the signed-in user.
  Future<List<Map<String, dynamic>>> fetchMutualSecretCrushes() async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return [];

    try {
      final response = await client.rpc('get_mutual_secret_crushes_v1');
      return List<Map<String, dynamic>>.from(response as List);
    } catch (error) {
      debugPrint('Error fetching mutual secret crushes: $error');
      rethrow;
    }
  }

  /// Add a private Secret Crush selection.
  Future<bool> addSecretCrush({
    required String contactName,
    required String contactIdentifier,
  }) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null ||
        user == null ||
        contactIdentifier.trim().isEmpty ||
        contactIdentifier == user.id) {
      return false;
    }

    try {
      final existingCrushes = await fetchSecretCrushes();
      if (existingCrushes.length >= 5 ||
          existingCrushes.any(
            (crush) =>
                crush['contact_identifier']?.toString() == contactIdentifier,
          )) {
        return false;
      }
      await client.from('secret_crushes').insert({
        'user_id': user.id,
        'contact_name': contactName,
        'contact_identifier': contactIdentifier,
        'status': 'Pending mutual match',
      });
      return true;
    } catch (e) {
      debugPrint('Error adding secret crush: $e');
      return false;
    }
  }

  /// Remove a private Secret Crush selection.
  Future<bool> removeSecretCrush(String contactIdentifier) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null || contactIdentifier.trim().isEmpty) {
      return false;
    }

    try {
      await client
          .from('secret_crushes')
          .delete()
          .eq('user_id', user.id)
          .eq('contact_identifier', contactIdentifier);
      return true;
    } catch (e) {
      debugPrint('Error removing secret crush: $e');
      return false;
    }
  }

  // ── Onboarding & Profile System Extensions ────────────────────────────────

  /// Fetch current user's structured profile
  Future<Map<String, dynamic>?> fetchCurrentUserProfile() async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return null;
    try {
      final response = await client
          .from('user_profiles')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();
      return response;
    } catch (e) {
      debugPrint('Error fetching user profile from Supabase: $e');
      return null;
    }
  }

  /// Upsert current user's profile
  Future<bool> saveUserProfile(Map<String, dynamic> data) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;
    try {
      await client.from('user_profiles').upsert({
        'user_id': user.id,
        ...data,
        'updated_at': DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('Error saving user profile to Supabase: $e');
      return false;
    }
  }

  /// Save personality profile
  Future<bool> savePersonalityProfile(Map<String, dynamic> data) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;
    try {
      await client.from('personality_profiles').upsert({
        'user_id': user.id,
        ...data,
        'updated_at': DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('Error saving personality profile: $e');
      return false;
    }
  }

  /// Save interest profile
  Future<bool> saveInterestProfile(Map<String, dynamic> data) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;
    try {
      await client.from('interest_profiles').upsert({
        'user_id': user.id,
        ...data,
        'updated_at': DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('Error saving interest profile: $e');
      return false;
    }
  }

  /// Save lifestyle profile
  Future<bool> saveLifestyleProfile(Map<String, dynamic> data) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;
    try {
      await client.from('lifestyle_profiles').upsert({
        'user_id': user.id,
        ...data,
        'updated_at': DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('Error saving lifestyle profile: $e');
      return false;
    }
  }

  /// Save relationship preferences
  Future<bool> saveRelationshipPreferences(Map<String, dynamic> data) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;
    try {
      await client.from('relationship_preferences').upsert({
        'user_id': user.id,
        ...data,
        'updated_at': DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('Error saving relationship preferences: $e');
      return false;
    }
  }

  /// Save social discovery preferences
  Future<bool> saveSocialPreferences(Map<String, dynamic> data) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;
    try {
      await client.from('social_preferences').upsert({
        'user_id': user.id,
        ...data,
        'updated_at': DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('Error saving social preferences: $e');
      return false;
    }
  }

  /// Save visibility preferences
  Future<bool> saveVisibilitySettings(Map<String, dynamic> data) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;
    try {
      await client.from('profile_visibility').upsert({
        'user_id': user.id,
        ...data,
        'updated_at': DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('Error saving visibility settings: $e');
      return false;
    }
  }

  /// Fetch onboarding progress
  Future<Map<String, dynamic>?> fetchOnboardingProgress() async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return null;
    try {
      final response = await client
          .from('onboarding_progress')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();
      return response;
    } catch (e) {
      debugPrint('Error fetching onboarding progress: $e');
      return null;
    }
  }

  /// Submit a user abuse/safety report to Supabase user_reports table
  Future<bool> submitUserReport({
    required String reportedUserId,
    required String category,
    String details = '',
  }) => _trustSafetyRepo.submitUserReport(
    reportedUserId: reportedUserId,
    category: category,
    details: details,
  );

  /// Delete the current account via the authenticated Edge Function.
  Future<bool> deleteCurrentUserAccount() async {
    final client = _client;
    if (client == null || currentUserId == null) return false;
    try {
      final response = await client.functions.invoke('delete-account');
      final responseData = response.data;
      if (response.status < 200 ||
          response.status >= 300 ||
          responseData is! Map ||
          responseData['success'] != true) {
        debugPrint(
          'delete-account Edge Function returned an unsuccessful response.',
        );
        return false;
      }
    } catch (e) {
      debugPrint('delete-account Edge Function error: $e');
      return false;
    }
    try {
      await AuthService.instance.signOut();
      return true;
    } catch (e) {
      debugPrint('Error signing out during account deletion: $e');
      return false;
    }
  }

  /// Mark all messages in a conversation as read
  Future<bool> markConversationRead(String conversationId) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;
    try {
      await client
          .from('messages')
          .update({'is_read': true})
          .eq('conversation_id', conversationId)
          .neq('sender_id', user.id)
          .eq('is_read', false);
      return true;
    } catch (e) {
      debugPrint('Error marking conversation as read: $e');
      return false;
    }
  }

  /// Update onboarding step
  Future<bool> updateOnboardingProgress({
    required int currentStep,
    required List<int> completedSteps,
    required String status,
  }) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;
    try {
      await client.from('onboarding_progress').upsert({
        'user_id': user.id,
        'current_step': currentStep,
        'completed_steps': completedSteps,
        'completion_status': status,
        'last_saved_at': DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('Error updating onboarding progress: $e');
      return false;
    }
  }

  /// Upload raw media bytes directly to R2 and return its stable reference.
  Future<String?> uploadMediaBytes({
    required Uint8List bytes,
    required String purpose,
    String? contentType,
  }) async {
    if (_client == null || currentUserId == null || contentType == null) {
      return null;
    }
    try {
      return await StorageMediaService.instance.uploadBinaryWithRetry(
        purpose: purpose,
        bytes: bytes,
        contentType: contentType,
        idempotencyKey: const Uuid().v4(),
      );
    } catch (e) {
      debugPrint('Error uploading media to R2: $e');
      return null;
    }
  }

  /// Uploads community post media to R2 with validation and metadata sync.
  Future<({String? url, String mediaType, String? errorMessage})>
  uploadCommunityPostMedia({
    required Uint8List bytes,
    required String rawPathOrExt,
    MediaKind fallbackKind = MediaKind.image,
    String? idempotencyKey,
    void Function(double progress, MediaUploadStage stage)? onProgress,
  }) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) {
      return (
        url: null,
        mediaType: fallbackKind == MediaKind.video ? 'video' : 'image',
        errorMessage: 'Please sign in to upload media.',
      );
    }

    final validation = StorageMediaService.validateMedia(
      bytes: bytes,
      bucket: 'photos',
      rawPathOrExt: rawPathOrExt,
      fallbackKind: fallbackKind,
    );
    final isVideo =
        validation.mimeType?.startsWith('video/') ??
        fallbackKind == MediaKind.video;
    final mediaType = isVideo ? 'video' : 'image';
    final contentType = validation.mimeType;
    if (!validation.isValid || contentType == null) {
      return (
        url: null,
        mediaType: mediaType,
        errorMessage:
            validation.errorMessage ?? 'Selected media file is not supported.',
      );
    }

    String mediaReference;
    try {
      mediaReference = await StorageMediaService.instance.uploadBinaryWithRetry(
        purpose: 'community_post',
        bytes: bytes,
        contentType: contentType,
        idempotencyKey: idempotencyKey ?? const Uuid().v4(),
        onProgress: onProgress,
      );
    } catch (e) {
      debugPrint('Error uploading community post media: $e');
      return (
        url: null,
        mediaType: mediaType,
        errorMessage: StorageMediaService.classifyError(e),
      );
    }

    try {
      await client.from('user_media').insert({
        'user_id': user.id,
        'object_key': mediaReference,
        'media_kind': mediaType,
        'content_type': contentType,
        'byte_size': bytes.length,
      });
    } catch (e) {
      debugPrint('Notice syncing community media metadata: $e');
    }

    return (url: mediaReference, mediaType: mediaType, errorMessage: null);
  }

  /// Uploads profile-only media directly to the private R2 media bucket.
  Future<String?> uploadUserPhoto({
    required Uint8List bytes,
    required String extension,
    bool isAvatar = false,
  }) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return null;

    final cleanExt = extension.replaceAll('.', '').toLowerCase();
    final ext = cleanExt.isEmpty ? 'jpg' : cleanExt;
    final mimeType = switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => null,
    };
    if (mimeType == null ||
        bytes.isEmpty ||
        bytes.length > StorageMediaService.photosBucketMaxBytes) {
      return null;
    }

    String? url;
    try {
      url = await uploadMediaBytes(
        bytes: bytes,
        purpose: isAvatar ? 'profile_avatar' : 'profile_gallery',
        contentType: mimeType,
      );
    } catch (e) {
      debugPrint('Error uploading profile media: $e');
      return null;
    }
    if (url == null) return null;

    try {
      if (isAvatar) {
        final existingRow = await client
            .from('profiles')
            .select('id')
            .eq('id', user.id)
            .maybeSingle();
        final avatarPayload = <String, dynamic>{
          'avatar_url': url,
          'avatar_urls': [url],
          'updated_at': DateTime.now().toIso8601String(),
        };
        if (existingRow != null) {
          await client.from('profiles').update(avatarPayload).eq('id', user.id);
        } else {
          await client.from('profiles').upsert({
            'id': user.id,
            if (user.email != null) 'email': user.email,
            ...avatarPayload,
          });
        }
      }
    } catch (e) {
      await StorageMediaService.instance.removeObjectQuietly(reference: url);
      debugPrint('Error saving profile photo: $e');
      return null;
    }

    try {
      await client.from('user_media').insert({
        'user_id': user.id,
        'object_key': url,
        'media_kind': 'image',
        'content_type': mimeType,
        'byte_size': bytes.length,
      });
    } catch (e) {
      debugPrint('Notice syncing uploaded media metadata: $e');
    }

    return url;
  }

  /// Upload a cover photo privately to R2 and update the profile references.
  Future<String?> uploadCoverPhoto({
    required Uint8List bytes,
    required String extension,
  }) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return null;

    final cleanExt = extension.replaceAll('.', '').toLowerCase();
    final ext = cleanExt.isEmpty ? 'jpg' : cleanExt;
    final contentType = switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => null,
    };
    if (contentType == null || bytes.isEmpty || bytes.length > 10485760) {
      return null;
    }
    String? effectiveUrl;

    try {
      effectiveUrl = await uploadMediaBytes(
        bytes: bytes,
        purpose: 'profile_cover',
        contentType: contentType,
      );
      if (effectiveUrl == null) {
        throw const R2MediaException('Could not upload the cover image to R2.');
      }
      final updatedProfile = await client
          .from('profiles')
          .update({
            'cover_url': effectiveUrl,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', user.id)
          .select('id')
          .maybeSingle();
      if (updatedProfile == null) {
        throw StateError('The profile cover could not be saved.');
      }
    } catch (e) {
      if (effectiveUrl != null) {
        await StorageMediaService.instance.removeObjectQuietly(
          reference: effectiveUrl,
        );
      }
      debugPrint('Error saving profile cover: $e');
      return null;
    }
    try {
      await client
          .from('user_profiles')
          .update({
            'cover_url': effectiveUrl,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('user_id', user.id);
    } catch (error) {
      AppLogger.log(
        'user_follows fallback upsert skipped (${error.runtimeType}).',
      );
    }
    try {
      await client.auth.updateUser(
        UserAttributes(data: {'cover_url': effectiveUrl}),
      );
    } catch (e) {
      debugPrint('Could not sync profile cover to auth metadata: $e');
    }

    return effectiveUrl;
  }

  /// Remove the current user's cover photo from `profiles`, `user_profiles`, and auth metadata.
  Future<bool> removeCoverPhoto() async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return false;

    try {
      final updatedProfile = await client
          .from('profiles')
          .update({
            'cover_url': null,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', user.id)
          .select('id')
          .maybeSingle();
      if (updatedProfile == null) {
        debugPrint('Profile cover removal affected no profile row.');
        return false;
      }
    } catch (e) {
      debugPrint('Error removing profile cover: $e');
      return false;
    }

    try {
      try {
        await client
            .from('user_profiles')
            .update({
              'cover_url': null,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('user_id', user.id);
      } catch (e) {
        debugPrint('Could not clear duplicate profile cover: $e');
      }
      try {
        await client.auth.updateUser(UserAttributes(data: {'cover_url': ''}));
      } catch (e) {
        debugPrint('Could not clear profile cover auth metadata: $e');
      }
      return true;
    } catch (e) {
      debugPrint('Error removing cover photo: $e');
      return false;
    }
  }

  /// Upload a Vibe video to R2 and publish a record.
  /// Cleans up the R2 object if database persistence fails.
  String? lastVibeUploadError;

  Future<String?> uploadVibeVideo({
    required Uint8List bytes,
    required String extension,
    required String prompt,
    required String audioTrack,
    String? caption,
    String? idempotencyKey,
    void Function(double progress, MediaUploadStage stage)? onProgress,
  }) async {
    lastVibeUploadError = null;
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) {
      lastVibeUploadError = 'Please sign in before publishing a Vibe.';
      return null;
    }

    final validation = StorageMediaService.validateMedia(
      bytes: bytes,
      bucket: 'vibe-videos',
      rawPathOrExt: extension,
      fallbackKind: MediaKind.video,
    );
    if (!validation.isValid || validation.mimeType == null) {
      lastVibeUploadError =
          validation.errorMessage ?? 'Selected video is not supported.';
      return null;
    }

    final ext = validation.normalizedExtension;
    const allowedVideoExtensions = {'mp4', 'mov', 'm4v'};
    if (!allowedVideoExtensions.contains(ext)) {
      lastVibeUploadError = 'Only MP4, MOV, or M4V videos are supported.';
      return null;
    }

    late final String videoRef;
    try {
      videoRef = await StorageMediaService.instance.uploadBinaryWithRetry(
        purpose: 'reel',
        bytes: bytes,
        contentType: validation.mimeType!,
        idempotencyKey: idempotencyKey ?? const Uuid().v4(),
        onProgress: onProgress,
      );
    } catch (e) {
      lastVibeUploadError = StorageMediaService.classifyError(e);
      debugPrint('Error uploading Vibe video to R2: $e');
      return null;
    }

    try {
      await client.from('user_media').insert({
        'user_id': user.id,
        'object_key': videoRef,
        'media_kind': 'vibe_video',
        'content_type': validation.mimeType!,
        'byte_size': bytes.length,
      });
      final cleanCaption = (caption != null && caption.trim().isNotEmpty)
          ? caption.trim()
          : prompt.trim();
      await client.from('vyom_reels').insert({
        'user_id': user.id,
        'object_key': videoRef,
        'caption': cleanCaption.isNotEmpty ? cleanCaption : 'Vibe Moment',
        'status': 'published',
      });
      return videoRef;
    } on PostgrestException catch (e) {
      if (e.code == '42703') {
        try {
          await client.from('vyom_reels').insert({
            'user_id': user.id,
            'video_url': videoRef,
            'prompt': prompt,
            'audio_track': audioTrack,
            if (caption != null && caption.trim().isNotEmpty)
              'caption': caption.trim(),
          });
          return videoRef;
        } catch (fallbackErr) {
          debugPrint('Fallback vyom_reels insert failed: $fallbackErr');
        }
      } else {
        debugPrint('Error saving vyom_reels row, cleaning up orphan: $e');
      }
      lastVibeUploadError = e.code == '42501'
          ? 'Verify your 18+ account details in Profile before publishing a Vibe.'
          : 'Could not save Vibe video metadata. Please retry.';
      await StorageMediaService.instance.removeObjectQuietly(
        reference: videoRef,
      );
      return null;
    } catch (e) {
      debugPrint('Error saving vyom_reels row, cleaning up orphan: $e');
      lastVibeUploadError = 'Could not save Vibe video. Please retry.';
      await StorageMediaService.instance.removeObjectQuietly(
        reference: videoRef,
      );
      return null;
    }
  }

  /// Fetch comments for a BARG post from `public.barg_comments`
  Future<List<Map<String, dynamic>>> fetchBargComments(
    String bargPostId, {
    int limit = 30,
  }) async {
    final client = _client;
    if (client == null || bargPostId.isEmpty) return [];
    try {
      final response = await client
          .from('barg_comments')
          .select(
            'barg_id,barg_text,barg_author_username,barg_author_full_name,barg_author_profile_pic_url,barg_likes_count,barg_timestamp',
          )
          .eq('barg_post_id', bargPostId)
          .order('barg_likes_count', ascending: false)
          .limit(limit);
      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      debugPrint('Notice fetching barg_comments: $e');
      return [];
    }
  }

  /// Fetch Vibe reels from Supabase `public.vyom_reels`
  Future<List<Map<String, dynamic>>> fetchVyomReels({
    double? nearbyRadiusKm,
  }) async {
    final client = _client;
    if (client == null || currentUserId == null) return [];

    if (nearbyRadiusKm != null) {
      try {
        final response = await client.rpc(
          'nearby_vyom_reels_v1',
          params: {'p_radius_km': nearbyRadiusKm, 'p_limit': 100},
        );
        final nearbyReels = List<Map<String, dynamic>>.from(response as List)
            .map((row) {
              final reel = Map<String, dynamic>.from(row['reel'] as Map);
              final distanceKm = (row['distance_km'] as num?)?.toDouble();
              if (distanceKm != null) reel['distance_km'] = distanceKm;
              return reel;
            })
            .toList();
        if (nearbyReels.isNotEmpty) {
          return nearbyReels;
        }
      } catch (error) {
        debugPrint(
          'Nearby Vibe query unavailable; using the standard Vibe feed: $error',
        );
      }
    }

    try {
      final response = await client
          .from('vyom_reels')
          .select()
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      debugPrint('Error fetching vyom_reels: $e');
      return [];
    }
  }

  List<Map<String, dynamic>>? _cachedBargPosts;
  DateTime? _cachedBargPostsAt;
  int _cachedBargPostsLimit = 0;

  /// Fetch synced BARG posts from Supabase `public.barg_posts`
  /// Caches offset=0 results in memory for 2 minutes for instant tab/feed loads.
  Future<List<Map<String, dynamic>>> fetchBargPosts({
    int limit = 50,
    int offset = 0,
    bool forceRefresh = false,
  }) async {
    final client = _client;
    if (client == null || currentUserId == null) return [];
    if (offset == 0 &&
        !forceRefresh &&
        _cachedBargPosts != null &&
        _cachedBargPostsAt != null &&
        _cachedBargPostsLimit >= limit &&
        DateTime.now().difference(_cachedBargPostsAt!) <
            const Duration(minutes: 2)) {
      return _cachedBargPosts!.take(limit).toList();
    }
    try {
      final response = await client
          .from('barg_posts')
          .select()
          .order('barg_timestamp', ascending: false)
          .order('barg_id', ascending: false)
          .range(offset, offset + limit - 1);
      final rows = List<Map<String, dynamic>>.from(response as List);
      if (offset == 0) {
        _cachedBargPosts = rows;
        _cachedBargPostsAt = DateTime.now();
        _cachedBargPostsLimit = limit;
      }
      return rows;
    } catch (e) {
      debugPrint('Error fetching barg_posts: $e');
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> fetchAllBargPosts({
    int pageSize = 100,
    bool forceRefresh = false,
  }) async {
    if (pageSize < 1) {
      throw ArgumentError.value(pageSize, 'pageSize');
    }

    final posts = <Map<String, dynamic>>[];
    var offset = 0;
    while (true) {
      final page = await fetchBargPosts(
        limit: pageSize,
        offset: offset,
        forceRefresh: forceRefresh && offset == 0,
      );
      posts.addAll(page);
      if (page.length < pageSize) return posts;
      offset += page.length;
    }
  }

  Future<List<Map<String, dynamic>>> fetchBargPostsForProfile({
    required String profileId,
    required String username,
    bool forceRefresh = false,
  }) async {
    final client = _client;
    final cleanUsername = username
        .trim()
        .replaceFirst(RegExp(r'^@'), '')
        .toLowerCase();
    final cleanProfileId = profileId.startsWith('barg_')
        ? profileId.substring(5).trim()
        : profileId.trim();

    if (client != null &&
        currentUserId != null &&
        (cleanUsername.isNotEmpty || cleanProfileId.isNotEmpty)) {
      try {
        final List<dynamic> rows;
        if (cleanUsername.isNotEmpty) {
          rows = await client
              .from('barg_posts')
              .select()
              .ilike('barg_owner_username', cleanUsername)
              .order('barg_timestamp', ascending: false)
              .order('barg_id', ascending: false);
        } else {
          rows = await client
              .from('barg_posts')
              .select()
              .eq('barg_owner_id', cleanProfileId)
              .order('barg_timestamp', ascending: false)
              .order('barg_id', ascending: false);
        }
        final mapped = List<Map<String, dynamic>>.from(rows);
        if (mapped.isNotEmpty || cleanUsername.isNotEmpty) {
          return mapped;
        }
      } catch (e) {
        debugPrint('Direct barg_posts profile query fallback: $e');
      }
    }

    final posts = await fetchAllBargPosts(forceRefresh: forceRefresh);
    return filterBargPostsForProfile(
      posts,
      profileId: profileId,
      username: username,
    );
  }

  @visibleForTesting
  static List<Map<String, dynamic>> filterBargPostsForProfile(
    Iterable<Map<String, dynamic>> posts, {
    required String profileId,
    required String username,
  }) {
    final normalizedUsername = username
        .trim()
        .replaceFirst(RegExp(r'^@'), '')
        .toLowerCase();
    final normalizedProfileId = profileId.startsWith('barg_')
        ? profileId.substring(5).toLowerCase()
        : profileId.trim().toLowerCase();
    final seen = <String>{};

    return posts.where((post) {
      final ownerUsername = (post['barg_owner_username']?.toString() ?? '')
          .trim()
          .replaceFirst(RegExp(r'^@'), '')
          .toLowerCase();
      final ownerId =
          post['barg_owner_id']?.toString().trim().toLowerCase() ?? '';
      final matchesUsername =
          normalizedUsername.isNotEmpty && ownerUsername == normalizedUsername;
      final matchesId =
          normalizedProfileId.isNotEmpty &&
          (ownerId == normalizedProfileId ||
              'barg_$ownerId' == profileId.toLowerCase());
      if (!matchesUsername && !matchesId) return false;

      final postId =
          post['barg_id']?.toString() ?? post['id']?.toString() ?? '';
      return postId.isEmpty || seen.add(postId);
    }).toList();
  }

  List<Map<String, dynamic>>? _cachedBargProfiles;
  DateTime? _cachedBargAt;
  int _cachedBargLimit = 0;

  static const _bargSelectBaseColumns =
      'barg_id,full_name,first_name,avatar_url,avatar_urls,barg_username,barg_full_name,barg_biography,barg_is_verified';
  static const _bargSelectMinimalColumns =
      'barg_id,barg_username,barg_full_name,barg_biography';
  static const _bargSelectImportedColumns =
      'barg_id,barg_username,barg_full_name,barg_biography,barg_profile_pic_url,barg_is_verified';
  static const _bargSelectImportedProfileColumns =
      'barg_id,barg_username,barg_full_name,barg_biography,barg_profile_pic_url';
  static const _bargSelectVariants = <String>[
    '$_bargSelectBaseColumns,barg_followers_count,barg_follows_count',
    '$_bargSelectBaseColumns,barg_followers_count,barg_following_count',
    '$_bargSelectBaseColumns,barg_followers_count',
    _bargSelectBaseColumns,
    '$_bargSelectBaseColumns,barg_profile_pic_url,barg_followers_count,barg_following_count',
    '$_bargSelectBaseColumns,barg_profile_pic_url,barg_followers_count,barg_follows_count',
    '$_bargSelectBaseColumns,barg_profile_pic_url,barg_followers_count',
    '$_bargSelectBaseColumns,barg_profile_pic_url',
    '$_bargSelectImportedColumns,barg_followers_count,barg_following_count',
    '$_bargSelectImportedColumns,barg_followers_count,barg_follows_count',
    '$_bargSelectImportedColumns,barg_followers_count',
    _bargSelectImportedColumns,
    '$_bargSelectImportedProfileColumns,barg_followers_count,barg_following_count',
    '$_bargSelectImportedProfileColumns,barg_followers_count,barg_follows_count',
    '$_bargSelectImportedProfileColumns,barg_followers_count',
    _bargSelectImportedProfileColumns,
    '$_bargSelectMinimalColumns,barg_followers_count,barg_following_count',
    '$_bargSelectMinimalColumns,barg_followers_count,barg_follows_count',
    _bargSelectMinimalColumns,
  ];

  /// Clear the short-lived `barg_profiles` memory cache so the next fetch hits Supabase.
  void invalidateBargProfilesCache() {
    _cachedBargProfiles = null;
    _cachedBargAt = null;
    _cachedBargLimit = 0;
  }

  /// Subscribe to live Postgres changes on `public.barg_profiles`.
  RealtimeChannel? subscribeToBargProfilesLive(VoidCallback onChanged) {
    final client = _client;
    if (client == null || currentUserId == null) return null;
    try {
      return client
          .channel(
            'vyom_barg_profiles_live_${DateTime.now().microsecondsSinceEpoch}',
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'barg_profiles',
            callback: (_) {
              invalidateBargProfilesCache();
              onChanged();
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('Error subscribing to live barg_profiles: $e');
      return null;
    }
  }

  /// Subscribe to live Postgres changes on `public.profiles` so newly
  /// signed-up users appear immediately in Discover for existing users.
  RealtimeChannel? subscribeToDiscoverProfilesLive(VoidCallback onChanged) {
    final client = _client;
    if (client == null || currentUserId == null) return null;
    try {
      return client
          .channel(
            'vyom_discover_profiles_live_${DateTime.now().microsecondsSinceEpoch}',
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'profiles',
            callback: (_) => onChanged(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'profiles',
            callback: (_) => onChanged(),
          )
          .subscribe();
    } catch (e) {
      debugPrint('Error subscribing to live profiles: $e');
      return null;
    }
  }

  /// Fetch legacy profiles from Supabase `public.barg_profiles`.
  /// Selects lightweight display columns and caches for 2 minutes.
  Future<List<Map<String, dynamic>>> fetchBargProfiles({
    int limit = 50,
    bool forceRefresh = false,
  }) async {
    final client = _client;
    if (client == null || currentUserId == null) return [];
    if (!forceRefresh &&
        _cachedBargProfiles != null &&
        _cachedBargAt != null &&
        _cachedBargLimit >= limit &&
        DateTime.now().difference(_cachedBargAt!) <
            const Duration(minutes: 2)) {
      return _cachedBargProfiles!.take(limit).toList();
    }
    try {
      final rpcResponse = await client.rpc(
        'get_barg_profiles_v1',
        params: {'p_limit': limit},
      );
      if (rpcResponse is List && rpcResponse.isNotEmpty) {
        final rpcRows = rpcResponse.map((raw) {
          final map = Map<String, dynamic>.from(raw as Map);
          final canonicalId =
              map['canonical_profile_id']?.toString().trim() ?? '';
          if (_uuidRegex.hasMatch(canonicalId)) {
            map['_canonical_profile_id'] = canonicalId;
          }
          return map;
        }).toList();
        return _cacheBargProfiles(rpcRows, limit);
      }
    } catch (rpcError) {
      debugPrint(
        'get_barg_profiles_v1 unavailable; falling back to table query: $rpcError',
      );
    }
    Object? lastError;
    for (final columns in _bargSelectVariants) {
      try {
        final orderedRows = await _queryBargProfiles(
          client,
          columns: columns,
          limit: limit,
          orderBySyncTime: true,
        );
        final verifiedRows = await _attachCanonicalProfileIds(
          client,
          orderedRows,
        );
        return _cacheBargProfiles(verifiedRows, limit);
      } catch (error) {
        lastError = error;
        if (!_isBargColumnSchemaError(error)) break;
        if (!error.toString().toLowerCase().contains('barg_synced_at')) {
          continue;
        }
        try {
          final rows = await _queryBargProfiles(
            client,
            columns: columns,
            limit: limit,
            orderBySyncTime: false,
          );
          final verifiedRows = await _attachCanonicalProfileIds(client, rows);
          return _cacheBargProfiles(verifiedRows, limit);
        } catch (fallbackError) {
          lastError = fallbackError;
          if (!_isBargColumnSchemaError(fallbackError)) break;
        }
      }
    }

    debugPrint('Error fetching barg_profiles: $lastError');
    return [];
  }

  Future<List<Map<String, dynamic>>> _attachCanonicalProfileIds(
    SupabaseClient client,
    List<Map<String, dynamic>> rows,
  ) async {
    if (rows.isEmpty) return rows;
    final candidateIds = rows
        .map((row) => (row['barg_id'] ?? row['id'])?.toString().trim() ?? '')
        .where(_uuidRegex.hasMatch)
        .toSet()
        .toList();
    final candidateUsernames = rows
        .map((row) => row['barg_username']?.toString().trim() ?? '')
        .map((u) => u.startsWith('@') ? u.substring(1) : u)
        .where((u) => u.isNotEmpty)
        .toSet()
        .toList();
    if (candidateIds.isEmpty && candidateUsernames.isEmpty) return rows;

    try {
      final canonicalById = <String, Map<String, dynamic>>{};
      final canonicalByUsername = <String, Map<String, dynamic>>{};
      final futures = <Future<dynamic>>[
        if (candidateIds.isNotEmpty)
          client.from('profiles').select().inFilter('id', candidateIds),
        if (candidateUsernames.isNotEmpty)
          client
              .from('profiles')
              .select()
              .inFilter('barg_username', candidateUsernames),
      ];
      final results = await Future.wait(futures);
      for (final res in results) {
        for (final row in (res as List)) {
          final map = Map<String, dynamic>.from(row as Map);
          final id = map['id']?.toString().trim() ?? '';
          if (id.isNotEmpty) canonicalById[id] = map;
          final uname = (map['barg_username']?.toString().trim() ?? '')
              .replaceFirst(RegExp(r'^@'), '')
              .toLowerCase();
          if (uname.isNotEmpty) canonicalByUsername[uname] = map;
        }
      }

      return rows.map((row) {
        final verifiedRow = Map<String, dynamic>.from(row);
        final bargId = (verifiedRow['barg_id'] ?? verifiedRow['id'])
            ?.toString()
            .trim();
        final uname = (verifiedRow['barg_username']?.toString().trim() ?? '')
            .replaceFirst(RegExp(r'^@'), '')
            .toLowerCase();
        final canonicalProfile =
            canonicalById[bargId] ?? canonicalByUsername[uname];
        if (canonicalProfile == null) {
          return verifiedRow;
        }
        final canonicalId = canonicalProfile['id']?.toString().trim() ?? '';
        final linkedProfile = <String, dynamic>{...verifiedRow};
        for (final entry in canonicalProfile.entries) {
          final val = entry.value;
          if (val == null) continue;
          if (val is String && val.trim().isEmpty) continue;
          if (val is List && val.isEmpty) continue;
          if ((entry.key == 'barg_followers_count' ||
                  entry.key == 'barg_follows_count' ||
                  entry.key == 'barg_following_count' ||
                  entry.key == 'followers_count' ||
                  entry.key == 'following_count') &&
              (val == 0 || val.toString() == '0') &&
              verifiedRow[entry.key] != null &&
              verifiedRow[entry.key].toString() != '0') {
            continue;
          }
          linkedProfile[entry.key] = val;
        }
        linkedProfile['barg_id'] = verifiedRow['barg_id'];
        linkedProfile['barg_username'] =
            verifiedRow['barg_username'] ?? canonicalProfile['barg_username'];
        if (_uuidRegex.hasMatch(canonicalId)) {
          linkedProfile['_canonical_profile_id'] = canonicalId;
        }
        return linkedProfile;
      }).toList();
    } catch (error) {
      debugPrint('Could not attach canonical profile IDs: $error');
      return rows;
    }
  }

  Future<List<Map<String, dynamic>>> _queryBargProfiles(
    SupabaseClient client, {
    required String columns,
    required int limit,
    required bool orderBySyncTime,
  }) async {
    final response = orderBySyncTime
        ? await client
              .from('barg_profiles')
              .select(columns)
              .order('barg_synced_at', ascending: false)
              .limit(limit)
        : await client.from('barg_profiles').select(columns).limit(limit);
    return List<Map<String, dynamic>>.from(response as List);
  }

  List<Map<String, dynamic>> _cacheBargProfiles(
    List<Map<String, dynamic>> rows,
    int limit,
  ) {
    _cachedBargProfiles = rows;
    _cachedBargAt = DateTime.now();
    _cachedBargLimit = limit;
    return rows;
  }

  static bool _isBargColumnSchemaError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('42703') ||
        message.contains('pgrst204') ||
        message.contains('schema cache') ||
        (message.contains('column') &&
            (message.contains('does not exist') ||
                message.contains('not found')));
  }

  /// Convert a `barg_profiles` row into a [ProfileModel]
  static String bargProfileImageUrl(Map<String, dynamic> row) {
    for (final key in const [
      'avatar_url',
      'profile_picture_url',
      'profile_pic_url',
      'barg_profile_pic_url',
      'barg_profile_picture_url',
      'barg_owner_profile_pic_url',
      'barg_author_profile_pic_url',
    ]) {
      final value = row[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }

    final avatarUrls = row['avatar_urls'];
    if (avatarUrls is List) {
      for (final value in avatarUrls) {
        final url = value?.toString().trim() ?? '';
        if (url.isNotEmpty) return url;
      }
    } else if (avatarUrls is String && avatarUrls.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(avatarUrls);
        if (decoded is List) {
          for (final value in decoded) {
            final url = value?.toString().trim() ?? '';
            if (url.isNotEmpty) return url;
          }
        }
      } catch (_) {
        // Ignore malformed legacy JSON and let the caller use the fallback.
      }
    }
    return '';
  }

  static int? _parseCountFromMap(
    Map<String, dynamic> c,
    Iterable<String> keys,
  ) {
    for (final key in keys) {
      if (!c.containsKey(key) || c[key] == null) continue;
      final value = c[key];
      if (value is num) {
        final count = value.toInt();
        if (count >= 0) return count;
        continue;
      }
      final raw = value.toString().replaceAll(',', '').trim().toUpperCase();
      if (raw.isEmpty) continue;
      final direct = int.tryParse(raw);
      if (direct != null && direct >= 0) return direct;
      if (raw.endsWith('K')) {
        final n = double.tryParse(raw.substring(0, raw.length - 1).trim());
        if (n != null && n >= 0) return (n * 1000).round();
      } else if (raw.endsWith('M')) {
        final n = double.tryParse(raw.substring(0, raw.length - 1).trim());
        if (n != null && n >= 0) return (n * 1000000).round();
      }
    }
    return null;
  }

  static ProfileModel bargProfileToModel(Map<String, dynamic> c) {
    String firstNonEmpty(Iterable<String> keys) {
      for (final key in keys) {
        final value = c[key]?.toString().trim() ?? '';
        if (value.isNotEmpty) return value;
      }
      return '';
    }

    final rawUsername = firstNonEmpty(const ['username', 'barg_username']);
    final username = rawUsername.startsWith('@')
        ? rawUsername.substring(1)
        : rawUsername;
    final fullName = firstNonEmpty(const [
      'full_name',
      'first_name',
      'barg_full_name',
    ]);
    final avatar = bargProfileImageUrl(c);
    final displayName = fullName.isNotEmpty
        ? fullName
        : (username.isNotEmpty ? username : 'VYOM Member');
    final bio = firstNonEmpty(const ['bio', 'biography', 'barg_biography']);
    final location = firstNonEmpty(const [
      'city',
      'location',
      'barg_location_name',
    ]);
    final canonicalId = firstNonEmpty(const [
      '_canonical_profile_id',
      '_verified_auth_user_id',
    ]);
    final profileId = _uuidRegex.hasMatch(canonicalId)
        ? canonicalId
        : 'barg_${c['barg_id'] ?? c['id'] ?? username}';
    final ageValue = c['age'];
    final age = ageValue is num
        ? ageValue.toInt()
        : int.tryParse(ageValue?.toString() ?? '');
    final canonicalProfession = firstNonEmpty(const [
      'profession',
      'archetype',
    ]);
    return ProfileModel(
      id: profileId,
      name: displayName,
      username: username.isNotEmpty ? username : null,
      age: age ?? 0,
      profession: canonicalProfession.isNotEmpty
          ? canonicalProfession
          : (username.isNotEmpty ? '@$username' : 'VYOM Member'),
      location: location,
      imageUrl: avatar,
      gender: c['gender']?.toString(),
      hasKnownAge: age != null && age > 0,
      compatibilityMatch: 0,
      hasPersonalizedMatch: false,
      distanceMiles: 0,
      isVerified:
          c['is_verified'] == true ||
          c['is_verified']?.toString().toLowerCase() == 'true' ||
          c['barg_is_verified'] == true ||
          c['barg_is_verified']?.toString().toLowerCase() == 'true' ||
          c['is_official'] == true ||
          c['barg_is_official'] == true,
      isOfficial: c['is_official'] == true,
      isPremium: c['is_premium'] == true,
      tags: _parseTags(c['tags']).isNotEmpty
          ? _parseTags(c['tags'])
          : const ['Member'],
      whyYouMatch: 'VYOM community member.',
      bio: bio.isNotEmpty ? bio : 'VYOM member profile.',
      zodiac: '',
      emotionalResonance: 0,
      archetype: c['archetype']?.toString(),
      attachmentStyle: c['attachment_style']?.toString(),
      loveLanguages: _parseTags(c['love_languages']),
      personalityAlignment: (c['personality_alignment'] as num?)?.toDouble(),
      followersCount: _parseCountFromMap(c, const [
        'followers_count',
        'barg_followers_count',
        'follower_count',
      ]),
      followingCount: _parseCountFromMap(c, const [
        'following_count',
        'followings_count',
        'barg_following_count',
        'barg_follows_count',
      ]),
    );
  }

  /// Fetch signup profiles and legacy profiles, deduplicated by account ID and handle.
  Future<List<ProfileModel>> fetchAllRecommendedProfiles({
    int bargLimit = 50,
  }) async {
    final results = await Future.wait([
      fetchDiscoverProfiles(),
      fetchBargProfiles(limit: bargLimit),
    ]);
    final signupProfiles = results[0] as List<ProfileModel>;
    final rawBarg = results[1] as List<Map<String, dynamic>>;
    final bargProfiles = rawBarg.map(bargProfileToModel).toList();

    final seenIds = signupProfiles.map((profile) => profile.id).toSet();
    final seenHandles = signupProfiles
        .map((profile) => profile.profession.trim().toLowerCase())
        .where((handle) => handle.startsWith('@'))
        .toSet();
    return <ProfileModel>[
      ...signupProfiles,
      ...bargProfiles.where((profile) {
        final handle = profile.profession.trim().toLowerCase();
        if (!seenIds.add(profile.id)) return false;
        if (handle.startsWith('@') && !seenHandles.add(handle)) return false;
        return true;
      }),
    ];
  }

  /// Extract primary thumbnail image URL and video URL from a `barg_posts` row
  static ({String? imageUrl, String? videoUrl}) extractBargMedia(
    Map<String, dynamic> post,
  ) {
    String? imageUrl;
    String? videoUrl;
    final items = post['barg_media_items'];
    if (items is List) {
      for (final item in items) {
        if (item is Map) {
          final kind = item['kind']?.toString().trim().toLowerCase() ?? '';
          final r2 = item['r2_url']?.toString().trim() ?? '';
          if (r2.isEmpty) continue;
          if (kind == 'image' && imageUrl == null) {
            imageUrl = r2;
          } else if (kind == 'video' && videoUrl == null) {
            videoUrl = r2;
          }
        }
      }
    }
    final fallbackUrl = post['barg_url']?.toString() ?? '';
    final fallbackPath =
        Uri.tryParse(fallbackUrl)?.path.toLowerCase() ??
        fallbackUrl.toLowerCase();
    final isVideoFallback = [
      '.mp4',
      '.mov',
      '.m4v',
      '.webm',
    ].any(fallbackPath.endsWith);
    if (videoUrl == null && isVideoFallback) {
      videoUrl = fallbackUrl;
    } else if (imageUrl == null && fallbackUrl.isNotEmpty && !isVideoFallback) {
      imageUrl = fallbackUrl;
    }
    return (imageUrl: imageUrl, videoUrl: videoUrl);
  }

  /// Get existing conversation with [partnerId] or create a new one in `public.conversations`
  Future<String?> getOrCreateConversation(String partnerId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        partnerId.isEmpty ||
        partnerId == myId ||
        !_isValidUuid(partnerId)) {
      return null;
    }
    try {
      final result = await client.rpc(
        'vyom_get_or_create_conversation',
        params: {'partner_id': partnerId},
      );
      return result?.toString();
    } catch (e) {
      debugPrint('Error creating/fetching conversation: $e');
      return null;
    }
  }

  /// Fetch user's live conversations from Supabase `public.conversations`
  /// Enriches each row with partner profile info & latest message.
  Future<List<Map<String, dynamic>>> fetchConversations() async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) return [];
    try {
      final response = await client.rpc('get_my_chat_inbox');
      final convs = List<Map<String, dynamic>>.from(response as List);
      if (convs.isEmpty) return convs;

      // Resolve partner IDs
      final partnerIds = <String>{};
      for (final c in convs) {
        final a = c['participant_a']?.toString() ?? '';
        final b = c['participant_b']?.toString() ?? '';
        final partnerId = (a == myId) ? b : a;
        if (partnerId.isNotEmpty) partnerIds.add(partnerId);
      }

      final Map<String, Map<String, dynamic>> partnerMap = {};
      if (partnerIds.isNotEmpty) {
        try {
          final profiles = await client.rpc(
            'get_chat_partner_profiles_v1',
            params: {'p_partner_ids': partnerIds.toList()},
          );
          for (final p in (profiles as List)) {
            final row = Map<String, dynamic>.from(p as Map);
            partnerMap[row['id'].toString()] = row;
          }
        } catch (rpcError) {
          debugPrint('get_chat_partner_profiles_v1 fallback: $rpcError');
          try {
            final profiles = await client
                .from('profiles')
                .select(
                  'id,first_name,full_name,age,avatar_url,avatar_urls,last_active_at,is_verified,is_official,is_premium',
                )
                .inFilter('id', partnerIds.toList());
            for (final p in (profiles as List)) {
              final row = Map<String, dynamic>.from(p as Map);
              partnerMap[row['id'].toString()] = row;
            }
          } catch (error) {
            debugPrint('Could not load chat partner profiles: $error');
          }
        }
      }

      final hiddenStatusIds = <String>{};
      try {
        final visibilityRows = await client
            .from('profile_visibility')
            .select('user_id,online_status')
            .inFilter('user_id', partnerIds.toList());
        hiddenStatusIds.addAll(
          (visibilityRows as List)
              .where((row) => (row as Map)['online_status'] == false)
              .map((row) => (row as Map)['user_id'].toString()),
        );
      } catch (error) {
        debugPrint('Could not load chat online-status visibility: $error');
        hiddenStatusIds.addAll(partnerIds);
      }

      final enriched = convs.map((c) {
        final row = Map<String, dynamic>.from(c);
        final a = row['participant_a']?.toString() ?? '';
        final b = row['participant_b']?.toString() ?? '';
        final partnerId = (a == myId) ? b : a;
        final partner = partnerMap[partnerId];
        if (partner != null) {
          final firstName = partner['first_name']?.toString().trim() ?? '';
          final fullName = partner['full_name']?.toString().trim() ?? '';
          final name = firstName.isNotEmpty
              ? firstName
              : fullName.isNotEmpty
              ? fullName
              : 'VYOM Match';
          String avatar = partner['avatar_url']?.toString() ?? '';
          if (avatar.isEmpty &&
              partner['avatar_urls'] is List &&
              (partner['avatar_urls'] as List).isNotEmpty) {
            avatar = (partner['avatar_urls'] as List).first.toString();
          }
          row['partner_id'] = partnerId;
          row['partner_name'] = name;
          row['partner_age'] = partner['age'] ?? 0;
          row['partner_verified'] =
              partner['is_verified'] == true ||
              partner['is_official'] == true ||
              partner['is_premium'] == true;
          row['partner_official'] = partner['is_official'] == true;
          row['partner_premium'] = partner['is_premium'] == true;
          // Stored profile scores are not pair-specific; match surfaces rank
          // each partner from the signed-in user's available signals.
          row['compatibility_score'] = 0;
          row['partner_last_active'] = partner['last_active_at']?.toString();
          row['partner_show_status'] = !hiddenStatusIds.contains(partnerId);
          if (avatar.isNotEmpty) row['partner_avatar'] = avatar;
        }
        return row;
      }).toList();
      DateTime lastActivity(Map<String, dynamic> row) {
        return DateTime.tryParse(row['last_message_at']?.toString() ?? '') ??
            DateTime.tryParse(row['created_at']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
      }

      enriched.sort((left, right) {
        return lastActivity(right).compareTo(lastActivity(left));
      });
      return enriched;
    } catch (e) {
      debugPrint('Error fetching conversations: $e');
      rethrow;
    }
  }

  /// Fetch total unread incoming messages count for the current user.
  Future<int> fetchUnreadMessagesCount() async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) return 0;
    try {
      final rows = await client.rpc('get_my_chat_inbox');
      return (rows as List).fold<int>(0, (total, row) {
        final count = (row as Map)['unread_count'];
        return total + (count is num ? count.toInt() : 0);
      });
    } catch (error) {
      AppLogger.log('Unread chat count query failed: $error');
      rethrow;
    }
  }

  /// Fetch unread notifications count for the current user.
  Future<int> fetchUnreadNotificationsCount() async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) return 0;
    try {
      final rows = await client
          .from('user_notifications')
          .select('id')
          .eq('user_id', myId)
          .isFilter('read_at', null);
      return (rows as List).length;
    } catch (error) {
      AppLogger.log('Unread notification count query failed: $error');
      rethrow;
    }
  }

  /// Fetch live communities from Supabase `public.communities`
  Future<List<Map<String, dynamic>>> fetchCommunities({int limit = 20}) async {
    final client = _client;
    final userId = currentUserId;
    if (client == null || userId == null) return [];
    try {
      final response = await client
          .from('communities')
          .select()
          .order('created_at', ascending: false)
          .limit(limit);
      final communities = List<Map<String, dynamic>>.from(response as List);
      if (communities.isEmpty) return communities;

      final metaResults = await Future.wait([
        client
            .from('community_members')
            .select('community_id,role')
            .eq('user_id', userId)
            .eq('status', 'active'),
        client
            .from('community_join_requests')
            .select('community_id,request_type')
            .eq('user_id', userId)
            .eq('status', 'pending'),
      ]);
      final membershipRows = metaResults[0] as List;
      final pendingRows = metaResults[1] as List;
      final memberships = {
        for (final row in membershipRows)
          (row as Map<String, dynamic>)['community_id']?.toString() ?? '':
              row['role']?.toString() ?? 'member',
      };
      final pendingById = {
        for (final row in pendingRows)
          (row as Map<String, dynamic>)['community_id']?.toString() ?? '':
              row['request_type']?.toString(),
      };
      final communityIds = communities
          .map((c) => c['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      final memberCounts = <String, int>{};
      if (communityIds.isNotEmpty) {
        try {
          final countRows = await client
              .from('community_members')
              .select('community_id')
              .inFilter('community_id', communityIds)
              .eq('status', 'active');
          for (final row in countRows as List) {
            final cid =
                (row as Map<String, dynamic>)['community_id']?.toString() ?? '';
            if (cid.isNotEmpty) {
              memberCounts[cid] = (memberCounts[cid] ?? 0) + 1;
            }
          }
        } catch (e) {
          debugPrint('Notice counting community members: $e');
        }
      }
      final enriched = communities.map((community) {
        final id = community['id']?.toString() ?? '';
        return {
          ...community,
          'is_joined': memberships.containsKey(id),
          'membership_role': memberships[id],
          'pending_request_type': memberships.containsKey(id)
              ? null
              : pendingById[id],
          'member_count': community['member_count'] ?? memberCounts[id],
        };
      }).toList();
      _ensureCommunityCacheScope();
      _cachedCommunities = enriched;
      _cachedJoinedCommunityIds.addAll(
        memberships.keys.where((id) => id.isNotEmpty),
      );
      return enriched;
    } catch (e) {
      debugPrint('Error fetching communities: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> fetchMyCommunities() async {
    final client = _client;
    final userId = currentUserId;
    if (client == null || userId == null) return [];
    try {
      final membershipRows = await client
          .from('community_members')
          .select('community_id,role')
          .eq('user_id', userId)
          .eq('status', 'active');
      final membershipById = <String, String>{};
      for (final value in membershipRows as List) {
        final row = value as Map<String, dynamic>;
        final communityId = row['community_id']?.toString() ?? '';
        if (communityId.isNotEmpty) {
          membershipById[communityId] = row['role']?.toString() ?? 'member';
        }
      }
      if (membershipById.isEmpty) return [];

      final response = await client
          .from('communities')
          .select()
          .inFilter('id', membershipById.keys.toList())
          .order('name');
      final myList = List<Map<String, dynamic>>.from(response as List)
          .map((row) {
            final id = row['id']?.toString() ?? '';
            return {
              ...row,
              'is_joined': true,
              'membership_role': membershipById[id],
            };
          })
          .toList();
      _ensureCommunityCacheScope();
      _cachedMyCommunities = myList;
      _cachedJoinedCommunityIds
        ..clear()
        ..addAll(membershipById.keys.where((id) => id.isNotEmpty));
      return myList;
    } catch (error) {
      debugPrint('Error fetching current user communities: $error');
      return [];
    }
  }

  /// Compute great-circle distance in kilometers between two coordinates.
  Future<String?> createCommunity({
    required String name,
    required String handle,
    required String description,
    required String category,
    String rules = '',
    String geoScope = 'worldwide',
    int radiusKm = 50,
    String country = '',
    double? latitude,
    double? longitude,
    bool requiresApproval = false,
  }) async {
    final client = _client;
    if (client == null ||
        currentUserId == null ||
        name.trim().length < 2 ||
        name.trim().length > 90 ||
        description.trim().isEmpty ||
        description.trim().length > 1000 ||
        category.trim().isEmpty ||
        category.trim().length > 80 ||
        rules.trim().length > 500) {
      return null;
    }
    try {
      final result = await client.rpc(
        'create_community_v2',
        params: {
          'p_name': name.trim(),
          'p_handle': handle.trim().toLowerCase(),
          'p_description': description.trim(),
          'p_category': category.trim(),
          'p_privacy': requiresApproval ? 'private' : 'public',
          'p_rules': rules.trim(),
          'p_geo_scope': geoScope,
          'p_radius_km': radiusKm.clamp(1, 500),
          'p_country': country.trim(),
          'p_latitude': latitude,
          'p_longitude': longitude,
          'p_requires_approval': requiresApproval,
        },
      );
      if (result is Map) {
        final createdId = result['community_id']?.toString();
        if (createdId != null && createdId.isNotEmpty) {
          _notifyCommunityMembershipChanged();
        }
        return createdId;
      }
      return null;
    } on PostgrestException catch (error) {
      if (error.code == '42703' || error.code == 'PGRST202') {
        try {
          final uid = currentUserId!;
          final inserted = await client
              .from('communities')
              .insert({
                'owner_id': uid,
                'created_by': uid,
                'name': name.trim(),
                'handle': handle.trim().toLowerCase(),
                'description': description.trim(),
                'category': category.trim(),
                'rules': rules.trim(),
                'geo_scope': geoScope,
                'radius_km': radiusKm.clamp(1, 500),
                'country': country.trim(),
                'latitude': latitude,
                'longitude': longitude,
                'requires_approval': requiresApproval,
              })
              .select('id')
              .single();
          final createdId = inserted['id']?.toString();
          if (createdId != null && createdId.isNotEmpty) {
            await client.from('community_members').upsert({
              'community_id': createdId,
              'user_id': uid,
              'role': 'owner',
              'status': 'active',
            }, onConflict: 'community_id,user_id');
            _notifyCommunityMembershipChanged();
          }
          return createdId;
        } catch (fallbackErr) {
          debugPrint('Direct community creation fallback failed: $fallbackErr');
          return null;
        }
      }
      debugPrint('Error creating community with requested settings: $error');
      return null;
    } catch (error) {
      debugPrint('Error creating community with requested settings: $error');
      return null;
    }
  }

  /// Fetch a single circle with current user's membership role & pending status.
  Future<Map<String, dynamic>?> fetchCommunityById(String communityId) async {
    final client = _client;
    final userId = currentUserId;
    if (client == null || userId == null || !_isValidUuid(communityId)) {
      return null;
    }
    try {
      final community = await client
          .from('communities')
          .select()
          .eq('id', communityId)
          .maybeSingle();
      if (community == null) return null;
      final membership = await client
          .from('community_members')
          .select('role,status')
          .eq('community_id', communityId)
          .eq('user_id', userId)
          .maybeSingle();
      String? pendingType;
      String? pendingRequestId;
      try {
        final req = await client
            .from('community_join_requests')
            .select('id,request_type,status')
            .eq('community_id', communityId)
            .eq('user_id', userId)
            .eq('status', 'pending')
            .maybeSingle();
        if (req != null) {
          pendingType = req['request_type']?.toString();
          pendingRequestId = req['id']?.toString();
        }
      } catch (error) {
        AppLogger.log(
          'user_follows fallback upsert skipped (${error.runtimeType}).',
        );
      }
      return {
        ...Map<String, dynamic>.from(community),
        'is_joined': membership?['status']?.toString() == 'active',
        'membership_role': membership?['role']?.toString(),
        'pending_request_type': pendingType,
        'pending_request_id': pendingRequestId,
      };
    } catch (e) {
      debugPrint('Error fetching community details: $e');
      return null;
    }
  }

  /// Update circle geo-scope, radius, approval mode, description & rules (Admin only).
  Future<bool> updateCommunitySettings({
    required String communityId,
    required String geoScope,
    required int radiusKm,
    required String country,
    double? latitude,
    double? longitude,
    required bool requiresApproval,
    String? description,
    String? rules,
  }) async {
    final client = _client;
    if (client == null || currentUserId == null || !_isValidUuid(communityId)) {
      return false;
    }
    try {
      await client.rpc(
        'update_community_settings_v1',
        params: {
          'p_community_id': communityId,
          'p_geo_scope': geoScope,
          'p_radius_km': radiusKm.clamp(1, 500),
          'p_country': country.trim(),
          'p_latitude': latitude,
          'p_longitude': longitude,
          'p_requires_approval': requiresApproval,
          'p_description': description?.trim(),
          'p_rules': rules?.trim(),
        },
      );
      return true;
    } catch (e) {
      debugPrint('Error updating community settings: $e');
      return false;
    }
  }

  /// Apply to join (or immediately join if open) a circle.
  Future<({bool success, String status, String? errorMessage})>
  applyOrJoinCommunity({
    required String communityId,
    String message = '',
  }) async {
    final client = _client;
    if (client == null || currentUserId == null || !_isValidUuid(communityId)) {
      return (
        success: false,
        status: 'error',
        errorMessage: 'Sign in to join this circle.',
      );
    }
    try {
      final res = await client.rpc(
        'apply_to_community_v1',
        params: {'p_community_id': communityId, 'p_message': message.trim()},
      );
      final status =
          (res is Map ? res['status']?.toString() : null) ?? 'active';
      _updateCachedCommunityMembership(
        communityId,
        joined: status != 'pending',
        pendingRequestType: status == 'pending' ? 'application' : null,
      );
      _notifyCommunityMembershipChanged();
      return (success: true, status: status, errorMessage: null);
    } on PostgrestException catch (e) {
      debugPrint('apply_to_community_v1 backend request failed: $e');
      return (
        success: false,
        status: 'error',
        errorMessage: e.code == 'PGRST202'
            ? 'Circle joining is temporarily unavailable. Please try again later.'
            : 'Could not join this circle. Please try again.',
      );
    } catch (e) {
      debugPrint('Error applying/joining circle: $e');
      return (
        success: false,
        status: 'error',
        errorMessage: e.toString().replaceAll(
          'PostgrestException(message: ',
          '',
        ),
      );
    }
  }

  /// Invite a user to join a circle (Admin only).
  Future<bool> inviteUserToCommunity({
    required String communityId,
    required String targetUserId,
    String message = '',
  }) async {
    final client = _client;
    if (client == null ||
        currentUserId == null ||
        !_isValidUuid(communityId) ||
        !_isValidUuid(targetUserId)) {
      return false;
    }
    try {
      await client.rpc(
        'invite_user_to_community_v1',
        params: {
          'p_community_id': communityId,
          'p_target_user_id': targetUserId,
          'p_message': message.trim(),
        },
      );
      AppLogger.log(
        'Community invite notification delivery requires an approved backend notification RPC.',
      );
      return true;
    } catch (e) {
      debugPrint('Error inviting user to circle: $e');
      return false;
    }
  }

  /// Fetch pending join applications for a circle (Admin view).
  Future<List<Map<String, dynamic>>> fetchCommunityJoinRequests(
    String communityId,
  ) async {
    final client = _client;
    if (client == null || currentUserId == null || !_isValidUuid(communityId)) {
      return [];
    }
    try {
      final rows = await client
          .from('community_join_requests')
          .select()
          .eq('community_id', communityId)
          .eq('status', 'pending')
          .eq('request_type', 'application')
          .order('created_at', ascending: false);
      final requests = List<Map<String, dynamic>>.from(rows as List);
      if (requests.isEmpty) return [];
      final userIds = requests
          .map((r) => r['user_id']?.toString() ?? '')
          .where(_isValidUuid)
          .toSet()
          .toList();
      final profiles = await _resolveProfilesByIds(userIds);
      final byId = {for (final p in profiles) p.id: p};
      return requests.map((r) {
        final uid = r['user_id']?.toString() ?? '';
        final p = byId[uid];
        return {
          ...r,
          'user_name': p?.name ?? 'VYOM Member',
          'user_avatar': p?.imageUrl ?? '',
          'user_location': p?.location ?? '',
        };
      }).toList();
    } catch (e) {
      debugPrint('Error fetching circle join requests: $e');
      return [];
    }
  }

  /// Fetch pending circle invitations for the current user.
  Future<List<Map<String, dynamic>>> fetchMyCommunityInvitations() async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) return [];
    try {
      final rows = await client
          .from('community_join_requests')
          .select(
            '*,community:communities(id,name,category,description,geo_scope,radius_km,country)',
          )
          .eq('user_id', myId)
          .eq('request_type', 'invitation')
          .eq('status', 'pending')
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(rows as List);
    } catch (e) {
      debugPrint('Error fetching my circle invitations: $e');
      return [];
    }
  }

  /// Accept or reject a circle application (as Admin) or invitation (as User).
  Future<bool> respondToCommunityRequest(String requestId, bool accept) async {
    final client = _client;
    if (client == null || currentUserId == null || !_isValidUuid(requestId)) {
      return false;
    }
    try {
      await client.rpc(
        'respond_community_request_v1',
        params: {'p_request_id': requestId, 'p_accept': accept},
      );
      _notifyCommunityMembershipChanged();
      return true;
    } catch (e) {
      debugPrint('Error responding to community request: $e');
      return false;
    }
  }

  /// Fetch active members of a circle with profile details.
  Future<List<Map<String, dynamic>>> fetchCommunityMembers(
    String communityId,
  ) async {
    final client = _client;
    if (client == null || currentUserId == null || !_isValidUuid(communityId)) {
      return [];
    }
    try {
      final rows = await client
          .from('community_members')
          .select('user_id,role,status,created_at')
          .eq('community_id', communityId)
          .eq('status', 'active');
      final members = List<Map<String, dynamic>>.from(rows as List);
      if (members.isEmpty) return [];
      final ids = members
          .map((m) => m['user_id']?.toString() ?? '')
          .where(_isValidUuid)
          .toSet()
          .toList();
      final profiles = await _resolveProfilesByIds(ids);
      final byId = {for (final p in profiles) p.id: p};
      return members.map((m) {
        final uid = m['user_id']?.toString() ?? '';
        final p = byId[uid];
        return {
          ...m,
          'user_name': p?.name ?? 'VYOM Member',
          'user_avatar': p?.imageUrl ?? '',
          'user_location': p?.location ?? '',
        };
      }).toList();
    } catch (e) {
      debugPrint('Error fetching circle members: $e');
      return [];
    }
  }

  /// Admin member management: 'remove', 'promote_admin', or 'demote_member'.
  Future<bool> manageCommunityMember({
    required String communityId,
    required String targetUserId,
    required String action,
  }) async {
    final client = _client;
    if (client == null ||
        currentUserId == null ||
        !_isValidUuid(communityId) ||
        !_isValidUuid(targetUserId)) {
      return false;
    }
    try {
      await client.rpc(
        'admin_manage_community_member_v1',
        params: {
          'p_community_id': communityId,
          'p_target_user_id': targetUserId,
          'p_action': action,
        },
      );
      return true;
    } catch (e) {
      debugPrint('Error managing circle member: $e');
      return false;
    }
  }

  /// Fetch live community events from Supabase `public.community_events`
  Future<List<Map<String, dynamic>>> fetchCommunityEvents({
    int limit = 20,
  }) async {
    try {
      return await fetchCommunityEventsOrThrow(limit: limit);
    } catch (e) {
      debugPrint('Error fetching community_events: $e');
      return [];
    }
  }

  /// Fetch community events while allowing the caller to distinguish errors
  /// from an empty event list.
  Future<List<Map<String, dynamic>>> fetchCommunityEventsOrThrow({
    int limit = 20,
  }) async {
    final client = _client;
    final userId = currentUserId;
    if (client == null || userId == null) return [];
    final response = await client
        .from('community_events')
        .select('*,community:communities(name)')
        .gte('starts_at', DateTime.now().toUtc().toIso8601String())
        .order('starts_at')
        .limit(limit);
    final events = List<Map<String, dynamic>>.from(response as List);
    if (events.isEmpty) return events;
    final eventIds = events
        .map((event) => event['id']?.toString() ?? '')
        .where(_isValidUuid)
        .toList();
    final rsvpRows = await client
        .from('community_event_rsvps')
        .select('event_id')
        .eq('user_id', userId)
        .eq('status', 'going')
        .inFilter('event_id', eventIds);
    final rsvpdEventIds = (rsvpRows as List)
        .map(
          (row) => (row as Map<String, dynamic>)['event_id']?.toString() ?? '',
        )
        .toSet();
    return events.map((event) {
      final community = event['community'];
      return {
        ...event,
        'circle_name': community is Map
            ? community['name']?.toString() ?? 'Community'
            : 'Community',
        'is_rsvpd': rsvpdEventIds.contains(event['id']?.toString()),
      };
    }).toList();
  }

  Future<bool> createCommunityEvent({
    required String communityId,
    required String title,
    required String description,
    required DateTime startsAt,
    required String format,
    String venue = '',
  }) async {
    final client = _client;
    final userId = currentUserId;
    if (client == null ||
        userId == null ||
        !_isValidUuid(communityId) ||
        title.trim().isEmpty ||
        title.trim().length > 120 ||
        description.trim().isEmpty ||
        description.trim().length > 2000 ||
        !startsAt.isAfter(DateTime.now()) ||
        !{'online', 'in_person'}.contains(format) ||
        venue.trim().length > 500) {
      return false;
    }
    try {
      await client.from('community_events').insert({
        'community_id': communityId,
        'created_by': userId,
        'title': title.trim(),
        'description': description.trim(),
        'starts_at': startsAt.toUtc().toIso8601String(),
        'format': format,
        'venue': venue.trim(),
      });
      return true;
    } catch (error) {
      debugPrint('Error creating community event: $error');
      return false;
    }
  }

  /// Join or leave a community in `public.community_members`
  Future<bool> toggleCommunityMembership(String communityId, bool join) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null || !_isValidUuid(communityId)) {
      return false;
    }
    try {
      if (join) {
        await client.rpc(
          'join_community',
          params: {'p_community_id': communityId},
        );
        _notifyCommunityMembershipChanged();
        return true;
      }

      final membership = await client
          .from('community_members')
          .select('role')
          .eq('community_id', communityId)
          .eq('user_id', user.id)
          .eq('status', 'active')
          .maybeSingle();
      if (membership == null ||
          membership['role'] == 'owner' ||
          membership['role'] == 'admin') {
        return false;
      }

      await client
          .from('community_members')
          .update({
            'status': 'left',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('community_id', communityId)
          .eq('user_id', user.id)
          .eq('status', 'active');
      _updateCachedCommunityMembership(communityId, joined: false);
      _notifyCommunityMembershipChanged();
      return true;
    } catch (e) {
      debugPrint('Error toggling community membership: $e');
      return false;
    }
  }

  /// RSVP or cancel RSVP for an event in `public.community_event_rsvps`
  Future<bool> toggleEventRsvp(String eventId, bool rsvp) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null || !_isValidUuid(eventId)) return false;
    try {
      if (rsvp) {
        await client.from('community_event_rsvps').upsert({
          'event_id': eventId,
          'user_id': user.id,
          'status': 'going',
        }, onConflict: 'event_id,user_id');
      } else {
        await client
            .from('community_event_rsvps')
            .delete()
            .eq('event_id', eventId)
            .eq('user_id', user.id);
      }
      return true;
    } catch (e) {
      debugPrint('Notice toggling event RSVP: $e');
      return false;
    }
  }

  /// Like or unlike a community post in `public.community_post_likes`
  Future<bool> togglePostLike(String postId, bool like) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null || !_isValidUuid(postId)) return false;
    try {
      final result = await client.rpc(
        'toggle_community_post_like',
        params: {'p_post_id': postId},
      );
      final likedNow = result is Map && result['liked'] == like;
      if (likedNow && like) {
        await _notifyPostAuthor(
          postId: postId,
          baseType: 'post_like',
          title: 'Post Liked',
          actionPhrase: 'liked your post.',
        );
      }
      return likedNow;
    } catch (e) {
      debugPrint('toggle_community_post_like backend dependency failed: $e');
      return false;
    }
  }

  Future<bool> voteCommunityPoll({
    required String pollId,
    required int optionIndex,
  }) async {
    final client = _client;
    if (client == null || !_isValidUuid(pollId) || optionIndex < 0) {
      return false;
    }
    try {
      await client.rpc(
        'submit_community_poll_vote',
        params: {
          'p_poll_id': pollId,
          'p_option_indices': [optionIndex],
        },
      );
      return true;
    } catch (error) {
      debugPrint(
        'submit_community_poll_vote backend dependency failed: $error',
      );
      return false;
    }
  }

  /// Fetch comments for a community post from `public.community_post_comments`
  Future<List<Map<String, dynamic>>> fetchPostComments(String postId) async {
    final client = _client;
    if (client == null || postId.isEmpty || !_isValidUuid(postId)) return [];
    try {
      final response = await client
          .from('community_post_comments')
          .select()
          .eq('post_id', postId)
          .order('created_at', ascending: true);
      final rows = List<Map<String, dynamic>>.from(response as List);
      bool needsName(Map<String, dynamic> r) {
        final name = r['author_name']?.toString().trim() ?? '';
        return name.isEmpty ||
            name == 'VYOM Member' ||
            name == 'User' ||
            name == 'You' ||
            name == 'Someone';
      }

      final missingNameIds = rows
          .where(needsName)
          .map(
            (r) => r['user_id']?.toString() ?? r['author_id']?.toString() ?? '',
          )
          .where((id) => _isValidUuid(id))
          .toSet()
          .toList();
      if (missingNameIds.isNotEmpty) {
        try {
          final profiles = await client
              .from('profiles')
              .select('id,first_name,full_name')
              .inFilter('id', missingNameIds);
          final nameMap = <String, String>{};
          for (final p in (profiles as List)) {
            final m = p as Map<String, dynamic>;
            final name = (m['full_name']?.toString().trim().isNotEmpty == true)
                ? m['full_name'].toString().trim()
                : (m['first_name']?.toString().trim() ?? 'VYOM Member');
            nameMap[m['id'].toString()] = name;
          }
          for (final r in rows) {
            final uid =
                r['user_id']?.toString() ?? r['author_id']?.toString() ?? '';
            if (needsName(r) && nameMap.containsKey(uid)) {
              r['author_name'] = nameMap[uid];
            }
          }
        } catch (error) {
          AppLogger.log(
            'user_follows fallback upsert skipped (${error.runtimeType}).',
          );
        }
      }
      return rows;
    } catch (e) {
      debugPrint('Notice fetching post comments: $e');
      return [];
    }
  }

  /// Add a comment to `public.community_post_comments`
  Future<bool> addPostComment(String postId, String content) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null ||
        user == null ||
        postId.isEmpty ||
        !_isValidUuid(postId) ||
        content.trim().isEmpty) {
      return false;
    }
    try {
      await client.rpc(
        'create_community_comment',
        params: {
          'p_post_id': postId,
          'p_content': content.trim(),
          'p_parent_comment_id': null,
        },
      );
      final preview = content.trim().length > 60
          ? '${content.trim().substring(0, 60)}...'
          : content.trim();
      await _notifyPostAuthor(
        postId: postId,
        baseType: 'post_comment',
        title: 'New Comment',
        actionPhrase: 'commented on your post: "$preview"',
      );
      return true;
    } catch (e) {
      debugPrint('create_community_comment backend dependency failed: $e');
      return false;
    }
  }

  /// Fetch notifications for the signed-in user from `public.user_notifications`
  /// and enrich each entry with parsed `base_type`, `target_id`, `actor_id`,
  /// `actor_name`, and `actor_avatar`.
  Future<List<Map<String, dynamic>>> fetchNotifications({
    int limit = 40,
  }) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return [];
    try {
      final response = await client
          .from('user_notifications')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(limit);
      final rows = List<Map<String, dynamic>>.from(response as List);
      final actorIds = <String>{};
      for (final row in rows) {
        final notification = NotificationPayload.fromRow(row);
        row['base_type'] = notification.eventType;
        row['target_id'] = notification.entityId;
        row['actor_id'] = notification.actorId;
        final actorId = notification.actorId;
        if (actorId != null && _isValidUuid(actorId)) {
          actorIds.add(actorId);
        }
      }

      if (actorIds.isNotEmpty) {
        try {
          final profiles = await client
              .from('profiles')
              .select(
                'id,full_name,first_name,avatar_url,is_verified,is_official,is_premium',
              )
              .inFilter('id', actorIds.toList());
          final byId = <String, Map<String, dynamic>>{};
          for (final p in (profiles as List)) {
            final map = Map<String, dynamic>.from(p as Map);
            byId[map['id']?.toString() ?? ''] = map;
          }
          for (final row in rows) {
            final actorId = row['actor_id']?.toString();
            final profile = actorId != null ? byId[actorId] : null;
            if (profile != null) {
              final fullName = profile['full_name']?.toString().trim() ?? '';
              final firstName = profile['first_name']?.toString().trim() ?? '';
              row['actor_name'] = fullName.isNotEmpty
                  ? fullName
                  : (firstName.isNotEmpty ? firstName : 'VYOM Member');
              row['actor_avatar'] = profile['avatar_url']?.toString() ?? '';
              row['actor_is_verified'] = profile['is_verified'] == true;
              row['actor_is_official'] = profile['is_official'] == true;
              row['actor_is_premium'] = profile['is_premium'] == true;
            }
          }
        } catch (error) {
          AppLogger.log(
            'user_follows fallback upsert skipped (${error.runtimeType}).',
          );
        }
      }

      return rows;
    } catch (e) {
      AppLogger.log('Notification query failed: $e');
      rethrow;
    }
  }

  /// Mark a single notification as read
  Future<void> markNotificationRead(String id) async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null || id.isEmpty) return;
    try {
      await client
          .from('user_notifications')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', id)
          .eq('user_id', user.id);
    } catch (e) {
      AppLogger.log('Mark notification read failed: $e');
      rethrow;
    }
  }

  /// Mark all notifications for current user as read
  Future<void> markAllNotificationsRead() async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return;
    try {
      await client
          .from('user_notifications')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('user_id', user.id)
          .isFilter('read_at', null);
    } catch (e) {
      AppLogger.log('Mark all notifications read failed: $e');
      rethrow;
    }
  }

  /// Public helper returning the signed-in user's display name.
  Future<String> currentUserDisplayName() => _myDisplayName();

  Future<String> _myDisplayName() async {
    try {
      final me = await fetchCurrentProfile();
      final full = me?['full_name']?.toString().trim() ?? '';
      if (full.isNotEmpty) return full;
      final first = me?['first_name']?.toString().trim() ?? '';
      if (first.isNotEmpty) return first;
    } catch (error) {
      AppLogger.log(
        'user_follows fallback upsert skipped (${error.runtimeType}).',
      );
    }
    return 'Someone';
  }

  Future<void> _notifyPostAuthor({
    required String postId,
    required String baseType,
    required String title,
    required String actionPhrase,
  }) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null || postId.isEmpty) return;

    final cleanId = postId.startsWith('comm_')
        ? postId.substring(5)
        : (postId.startsWith('barg_') ? postId.substring(5) : postId);
    if (!_isValidUuid(cleanId)) return;

    try {
      final post = await client
          .from('community_posts')
          .select('user_id')
          .eq('id', cleanId)
          .maybeSingle();
      final authorId = post?['user_id']?.toString() ?? '';
      if (authorId.isEmpty || authorId == myId) return;
      final myName = await _myDisplayName();
      await _notifyUser(
        recipientId: authorId,
        baseType: baseType,
        title: title,
        body: '$myName $actionPhrase',
        actorId: myId,
        targetId: cleanId,
      );
    } catch (error) {
      AppLogger.log(
        'user_follows fallback upsert skipped (${error.runtimeType}).',
      );
    }
  }

  /// Notification delivery is server-owned. This client intentionally does not
  /// insert into `public.user_notifications`; use the approved backend RPC once
  /// it is supplied and deployed.
  Future<void> _notifyUser({
    required String recipientId,
    required String baseType,
    required String title,
    required String body,
    String? actorId,
    String? targetId,
  }) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        recipientId.isEmpty ||
        recipientId == myId ||
        recipientId.startsWith('barg_') ||
        !_isValidUuid(recipientId)) {
      return;
    }
    AppLogger.log(
      'Notification delivery skipped; approved backend notification RPC is not configured '
      '(event=$baseType, recipient=${recipientId.substring(0, 8)}).',
    );
  }

  /// Fetch Top, Trending, or New Creators from Supabase (`fetch_top_creators_v1`
  /// with live fallback to `public.profiles` + `public.barg_profiles`).
  Future<List<ProfileModel>> fetchCreatorsByCategory(
    String category, {
    int limit = 30,
  }) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null) return [];
    final cat = category.trim().toLowerCase();

    try {
      final rpcRows = await client.rpc(
        'fetch_top_creators_v1',
        params: {'p_category': cat, 'p_limit': limit},
      );
      if (rpcRows is List && rpcRows.isNotEmpty) {
        return rpcRows
            .map((r) => _profileFromMap(Map<String, dynamic>.from(r as Map)))
            .where((p) => p.id.isNotEmpty && p.id != myId)
            .toList();
      }
    } catch (_) {}

    try {
      final hidden = await fetchBlockedAndMutedIds();
      var query = client.from('profiles').select();
      if (myId != null) query = query.neq('id', myId);
      final orderCol = cat == 'new'
          ? 'created_at'
          : (cat == 'trending' ? 'updated_at' : 'barg_followers_count');
      final rows = await query
          .order(orderCol, ascending: false)
          .limit(limit * 2);

      final out = <ProfileModel>[];
      final seenIds = <String>{};
      final seenHandles = <String>{};

      for (final r in (rows as List)) {
        final m = Map<String, dynamic>.from(r as Map);
        final model = _profileFromMap(m);
        if (model.id.isEmpty || hidden.contains(model.id)) continue;
        final isCreator =
            model.isVerified ||
            model.isOfficial ||
            (model.username?.isNotEmpty == true) ||
            model.profession.toLowerCase().contains('creator');
        if (!isCreator) continue;
        if (!seenIds.add(model.id)) continue;
        if (model.username != null) {
          seenHandles.add(model.username!.toLowerCase());
        }
        out.add(model);
        if (out.length >= limit) break;
      }

      if (out.length < limit) {
        final bargRows = await fetchBargProfiles(limit: limit);
        for (final b in bargRows) {
          final model = bargProfileToModel(b);
          if (model.id.isEmpty ||
              model.id == myId ||
              hidden.contains(model.id)) {
            continue;
          }
          if (!seenIds.add(model.id)) continue;
          final handle = model.username?.toLowerCase();
          if (handle != null && !seenHandles.add(handle)) continue;
          out.add(model);
          if (out.length >= limit) break;
        }
      }

      if (cat == 'top') {
        out.sort(
          (a, b) => (b.followersCount ?? 0).compareTo(a.followersCount ?? 0),
        );
      }
      return out;
    } catch (e) {
      debugPrint('Error fetching creators ($category): $e');
      return [];
    }
  }

  /// Fetch a single user's `ProfileModel` by ID for notification deep-linking.
  Future<ProfileModel?> fetchProfileById(String userId) async {
    final client = _client;
    if (client == null || userId.isEmpty || !_isValidUuid(userId)) return null;
    try {
      final row = await client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      if (row == null) return null;
      return _profileFromMap(Map<String, dynamic>.from(row));
    } catch (e) {
      debugPrint('Error fetching profile by id: $e');
      return null;
    }
  }

  /// Fetch a single community or BARG post by ID for notification deep-linking.
  Future<Map<String, dynamic>?> fetchPostById(String postId) async {
    final client = _client;
    if (client == null || postId.isEmpty) return null;
    final cleanId = postId.startsWith('comm_')
        ? postId.substring(5)
        : (postId.startsWith('barg_') ? postId.substring(5) : postId);

    if (_isValidUuid(cleanId)) {
      try {
        final row = await client
            .from('community_posts')
            .select()
            .eq('id', cleanId)
            .maybeSingle();
        if (row != null) {
          final map = Map<String, dynamic>.from(row);
          final authorId =
              map['author_id']?.toString() ?? map['user_id']?.toString() ?? '';
          if (_isValidUuid(authorId)) {
            final author = await client
                .from('profiles')
                .select(
                  'full_name,first_name,avatar_url,is_verified,is_official,is_premium',
                )
                .eq('id', authorId)
                .maybeSingle();
            if (author != null) {
              final full = author['full_name']?.toString().trim() ?? '';
              final first = author['first_name']?.toString().trim() ?? '';
              map['author_name'] = full.isNotEmpty
                  ? full
                  : (first.isNotEmpty ? first : 'VYOM Member');
              map['author_avatar'] = author['avatar_url']?.toString() ?? '';
              map['author_is_verified'] = author['is_verified'] == true;
              map['author_is_official'] = author['is_official'] == true;
              map['author_is_premium'] = author['is_premium'] == true;
            }
          }
          final viewerId = currentUserId;
          if (_isValidUuid(viewerId ?? '')) {
            try {
              final like = await client
                  .from('community_post_likes')
                  .select('post_id')
                  .eq('post_id', cleanId)
                  .eq('user_id', viewerId!)
                  .maybeSingle();
              map['is_liked'] = like != null;
              map['like_state_available'] = true;
            } catch (error) {
              debugPrint('Could not load post like state: $error');
              map['like_state_available'] = false;
            }
          } else {
            map['like_state_available'] = false;
          }
          map['source'] = 'community';
          return map;
        }
      } catch (e) {
        debugPrint('Error fetching community post by id: $e');
      }
    }

    try {
      final bargRow = await client
          .from('barg_posts')
          .select()
          .eq('barg_id', cleanId)
          .maybeSingle();
      if (bargRow != null) {
        final map = Map<String, dynamic>.from(bargRow);
        map['source'] = 'barg';
        return map;
      }
    } catch (error) {
      AppLogger.log('barg_posts lookup skipped (${error.runtimeType}).');
    }
    return null;
  }

  /// Build a `ChatThreadModel` for [conversationId] (used by message notifications).
  Future<ChatThreadModel?> fetchChatThreadByConversationId(
    String conversationId, {
    String? partnerId,
  }) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null || !_isValidUuid(conversationId)) {
      return null;
    }
    try {
      String resolvedPartnerId = partnerId ?? '';
      if (resolvedPartnerId.isEmpty) {
        final parts = await client
            .from('conversation_participants')
            .select('user_id')
            .eq('conversation_id', conversationId);
        for (final p in (parts as List)) {
          final uid = (p as Map)['user_id']?.toString() ?? '';
          if (uid.isNotEmpty && uid != myId) {
            resolvedPartnerId = uid;
            break;
          }
        }
      }
      final partner = _isValidUuid(resolvedPartnerId)
          ? await fetchProfileById(resolvedPartnerId)
          : null;
      return ChatThreadModel(
        id: conversationId,
        partnerId: resolvedPartnerId,
        senderName: partner?.name ?? 'VYOM Member',
        senderAge: partner?.age ?? 25,
        avatarUrl: partner?.imageUrl ?? '',
        lastMessage: '',
        timeAgo: 'Now',
        matchPercentage: 0,
        isVerified: partner?.isVerified ?? false,
        isOfficial: partner?.isOfficial ?? false,
        isPremium: partner?.isPremium ?? false,
      );
    } catch (e) {
      debugPrint('Error building chat thread for notification: $e');
      return null;
    }
  }

  /// Fetch places / locations from `public.barg_locations`
  Future<List<Map<String, dynamic>>> fetchPlaces({int limit = 10}) async {
    final client = _client;
    if (client == null) return [];
    try {
      final response = await client
          .from('barg_locations')
          .select()
          .limit(limit);
      return List<Map<String, dynamic>>.from(response as List);
    } catch (e) {
      debugPrint('Error fetching barg_locations: $e');
      return [];
    }
  }

  /// Upload verification media privately and record a pending manual review.
  Future<bool> submitVerificationMedia({
    required Uint8List bytes,
    required String fileName,
    String contentType = 'image/jpeg',
  }) async {
    final client = _client;
    final uid = currentUserId;
    if (client == null || uid == null) return false;
    String? mediaReference;
    try {
      final validation = StorageMediaService.validateMedia(
        bytes: bytes,
        bucket: 'verification-docs',
        rawPathOrExt: fileName,
        fallbackKind: contentType.startsWith('video/')
            ? MediaKind.video
            : MediaKind.image,
      );
      if (!validation.isValid || validation.mimeType != contentType) {
        return false;
      }
      mediaReference = await StorageMediaService.instance.uploadBinaryWithRetry(
        purpose: 'verification',
        bytes: bytes,
        contentType: contentType,
        idempotencyKey: const Uuid().v4(),
      );
      await client.from('verification_submissions').insert({
        'user_id': uid,
        'storage_path': mediaReference,
        'status': 'pending',
      });
      return true;
    } catch (error) {
      if (mediaReference != null) {
        await StorageMediaService.instance.removeObjectQuietly(
          reference: mediaReference,
        );
      }
      debugPrint('Error submitting verification media: $error');
      return false;
    }
  }

  /// Fetch the current user's verification badge and latest review status.
  Future<Map<String, dynamic>?> fetchVerificationStatus() async {
    final client = _client;
    final user = AuthService.instance.currentUser;
    if (client == null || user == null) return null;

    try {
      final profile = await client
          .from('profiles')
          .select('is_verified')
          .eq('id', user.id)
          .maybeSingle();
      final submissions = await client
          .from('verification_submissions')
          .select('status,submitted_at')
          .eq('user_id', user.id)
          .order('submitted_at', ascending: false)
          .limit(1);
      final submissionRows = List<Map<String, dynamic>>.from(
        submissions as List,
      );
      final latest = submissionRows.isEmpty ? null : submissionRows.first;
      return {
        'is_verified': profile?['is_verified'] == true,
        'submission_status': latest?['status']?.toString(),
        'submitted_at': latest?['submitted_at']?.toString(),
      };
    } catch (error) {
      debugPrint('Error fetching verification status: $error');
      rethrow;
    }
  }

  /// Record VIP tier activation in `public.profiles`
  Future<bool> activateVipTier(String tierName) async {
    final client = _client;
    final uid = currentUserId;
    if (client == null || uid == null) return false;
    try {
      await client
          .from('profiles')
          .update({
            'is_premium': tierName.toLowerCase() != 'free',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', uid);
      return true;
    } catch (e) {
      debugPrint('Error activating VIP tier: $e');
      return false;
    }
  }

  /// Update the current user's last active timestamp in `public.profiles`.
  Future<void> updateMyPresence() async {
    final client = _client;
    final uid = currentUserId;
    if (client == null || uid == null) return;
    try {
      await client.rpc('touch_my_presence');
    } catch (error) {
      debugPrint('Error updating online presence: $error');
    }
  }

  /// Record the user's current device, OS, app version, and timezone for Admin analytics.
  Future<void> recordDeviceSession() async {
    final client = _client;
    final uid = currentUserId;
    if (client == null || uid == null) return;
    final osName = kIsWeb
        ? 'Web'
        : switch (defaultTargetPlatform) {
            TargetPlatform.android => 'Android',
            TargetPlatform.iOS => 'iOS',
            TargetPlatform.windows => 'Windows',
            TargetPlatform.macOS => 'macOS',
            TargetPlatform.linux => 'Linux',
            TargetPlatform.fuchsia => 'Fuchsia',
          };
    try {
      await client.from('user_device_sessions').upsert({
        'user_id': uid,
        'device_model': kIsWeb ? 'Browser' : '$osName Device',
        'os_name': osName,
        'app_version': '1.0.3+4',
        'timezone_name': DateTime.now().timeZoneName,
        'last_seen_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id,device_model,os_name');
    } catch (error) {
      debugPrint('Device telemetry notice: $error');
    }
  }

  /// Fetch a chat partner's real last-seen timestamp and online status.
  /// Returns `{partnerId, lastSeenAt, isOnline, showStatus}`.
  Future<Map<String, dynamic>> fetchPartnerPresence(
    String conversationId, {
    String? partnerId,
  }) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null) {
      return {
        'partnerId': partnerId ?? '',
        'isOnline': false,
        'showStatus': true,
      };
    }

    String resolvedPartnerId = partnerId ?? '';
    int? autoDeleteHours;
    try {
      if (conversationId.isNotEmpty &&
          !conversationId.startsWith('demo_chat_')) {
        try {
          final conv = await client
              .from('conversations')
              .select('participant_a,participant_b,auto_delete_hours')
              .eq('id', conversationId)
              .maybeSingle();
          if (conv != null) {
            if (resolvedPartnerId.isEmpty) {
              final a = conv['participant_a']?.toString() ?? '';
              final b = conv['participant_b']?.toString() ?? '';
              resolvedPartnerId = (a == myId) ? b : a;
            }
            autoDeleteHours = (conv['auto_delete_hours'] as num?)?.toInt();
          }
        } catch (_) {
          if (resolvedPartnerId.isEmpty) {
            final conv = await client
                .from('conversations')
                .select('participant_a,participant_b')
                .eq('id', conversationId)
                .maybeSingle();
            if (conv != null) {
              final a = conv['participant_a']?.toString() ?? '';
              final b = conv['participant_b']?.toString() ?? '';
              resolvedPartnerId = (a == myId) ? b : a;
            }
          }
        }
      }

      if (resolvedPartnerId.isEmpty) {
        return {
          'partnerId': '',
          'isOnline': false,
          'showStatus': true,
          'autoDeleteHours': autoDeleteHours,
        };
      }

      bool showStatus = true;
      try {
        final vis = await client
            .from('profile_visibility')
            .select('online_status')
            .eq('user_id', resolvedPartnerId)
            .maybeSingle();
        if (vis != null && vis['online_status'] == false) {
          showStatus = false;
        }
      } catch (error) {
        debugPrint('Could not load online-status visibility: $error');
        showStatus = false;
      }

      final profile = await client
          .from('profiles')
          .select('last_active_at,location')
          .eq('id', resolvedPartnerId)
          .maybeSingle();

      DateTime? lastSeenAt;
      final rawTs = profile?['last_active_at']?.toString();
      if (rawTs != null && rawTs.isNotEmpty) {
        lastSeenAt = DateTime.tryParse(rawTs)?.toLocal();
      }
      final partnerLocation = profile?['location']?.toString().trim() ?? '';

      final bool isOnline =
          showStatus &&
          lastSeenAt != null &&
          DateTime.now().difference(lastSeenAt) >= Duration.zero &&
          DateTime.now().difference(lastSeenAt) < const Duration(minutes: 3);

      return {
        'partnerId': resolvedPartnerId,
        'lastSeenAt': lastSeenAt,
        'isOnline': isOnline,
        'showStatus': showStatus,
        'partnerLocation': partnerLocation,
        'autoDeleteHours': autoDeleteHours,
      };
    } catch (error) {
      debugPrint('Could not load chat partner presence: $error');
      return {
        'partnerId': resolvedPartnerId,
        'isOnline': false,
        'showStatus': false,
        'autoDeleteHours': autoDeleteHours,
      };
    }
  }

  /// Delete all messages in [conversationId] (participant only).
  Future<bool> deleteConversationChat(String conversationId) async {
    final client = _client;
    if (client == null ||
        currentUserId == null ||
        !_isValidUuid(conversationId)) {
      return false;
    }
    try {
      final result = await client.rpc(
        'delete_conversation_messages_v1',
        params: {'p_conversation_id': conversationId},
      );
      return result == true;
    } catch (e) {
      debugPrint('Error deleting chat messages: $e');
      return false;
    }
  }

  /// Configure automatic disappearing messages timer for [conversationId].
  /// Pass `null` to turn off auto-delete, or `1`, `24`, `168` (7d), `720` (30d).
  Future<bool> setConversationAutoDelete(
    String conversationId,
    int? hours,
  ) async {
    final client = _client;
    if (client == null ||
        currentUserId == null ||
        !_isValidUuid(conversationId)) {
      return false;
    }
    try {
      await client.rpc(
        'set_conversation_auto_delete_v1',
        params: {'p_conversation_id': conversationId, 'p_hours': hours},
      );
      return true;
    } catch (e) {
      debugPrint('Error updating chat auto-delete timer: $e');
      return false;
    }
  }

  /// Purge expired disappearing messages in [conversationId].
  Future<void> purgeExpiredMessages(String conversationId) async {
    final client = _client;
    if (client == null ||
        currentUserId == null ||
        !_isValidUuid(conversationId)) {
      return;
    }
    try {
      await client.rpc(
        'purge_expired_messages_v1',
        params: {'p_conversation_id': conversationId},
      );
    } catch (error) {
      AppLogger.log(
        'user_follows fallback upsert skipped (${error.runtimeType}).',
      );
    }
  }

  /// Fetch all non-empty photo URLs from `profiles.avatar_urls` and `avatar_url`.
  Future<List<String>> fetchProfileGalleryUrls(String userId) async {
    final client = _client;
    if (client == null || !_isValidUuid(userId)) return const [];
    try {
      final row = await client
          .from('profiles')
          .select('avatar_url, avatar_urls')
          .eq('id', userId)
          .maybeSingle();
      if (row == null) return const [];
      final urls = <String>[];
      final rawList = row['avatar_urls'];
      if (rawList is List) {
        for (final item in rawList) {
          final url = item?.toString().trim() ?? '';
          if (url.isNotEmpty && !urls.contains(url)) urls.add(url);
        }
      }
      final fallback = row['avatar_url']?.toString().trim() ?? '';
      if (fallback.isNotEmpty && !urls.contains(fallback)) {
        urls.add(fallback);
      }
      return urls;
    } catch (e) {
      debugPrint('Error fetching profile gallery URLs: $e');
      return const [];
    }
  }

  /// Fetch visible profile highlights for [userId].
  Future<List<Map<String, dynamic>>> fetchProfileHighlights(
    String userId,
  ) async {
    final client = _client;
    if (client == null || !_isValidUuid(userId)) return const [];
    try {
      final rows = await client
          .from('profile_highlights')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(rows as List);
    } catch (e) {
      debugPrint('Notice fetching profile highlights: $e');
      return const [];
    }
  }

  /// Create a profile highlight reusing an existing post/Vibe media URL.
  Future<bool> createProfileHighlight({
    required String category,
    required String title,
    required String mediaUrl,
    String mediaType = 'image',
    String? sourcePostId,
    String visibility = 'public',
  }) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null ||
        myId == null ||
        category.trim().isEmpty ||
        title.trim().isEmpty ||
        mediaUrl.trim().isEmpty) {
      return false;
    }
    try {
      await client.from('profile_highlights').insert({
        'user_id': myId,
        'category': category.trim(),
        'title': title.trim(),
        'media_url': mediaUrl.trim(),
        'media_type': mediaType == 'video' ? 'video' : 'image',
        'source_post_id': ?sourcePostId,
        'visibility': visibility,
      });
      return true;
    } catch (e) {
      debugPrint('Error creating profile highlight: $e');
      return false;
    }
  }

  /// Delete an owned profile highlight by [highlightId].
  Future<bool> deleteProfileHighlight(String highlightId) async {
    final client = _client;
    final myId = currentUserId;
    if (client == null || myId == null || !_isValidUuid(highlightId)) {
      return false;
    }
    try {
      await client
          .from('profile_highlights')
          .delete()
          .eq('id', highlightId)
          .eq('user_id', myId);
      return true;
    } catch (e) {
      debugPrint('Error deleting profile highlight: $e');
      return false;
    }
  }
}
