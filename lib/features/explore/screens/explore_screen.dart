import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/services/storage_media_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/count_formatter.dart';
import '../../../core/utils/post_timestamp_formatter.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../core/widgets/navigation/custom_app_bar.dart';
import '../../../core/widgets/states/vyom_skeleton.dart';
import '../../../models/profile_model.dart';
import '../services/explore_feed_ranker.dart';
import '../utils/community_post_media_reference.dart';

enum ExplorePostKind { image, video, text }

class _ExplorePost {
  final String id;
  final String authorName;
  final String handle;
  final String avatarUrl;
  final bool isVerified;
  final String timeAgo;
  final DateTime? createdAt;
  final String location;
  final String text;
  final String? mediaUrl;
  final String? videoUrl;
  final ExplorePostKind kind;
  final List<String> tags;
  final int likes;
  final int comments;
  final ProfileModel? authorProfile;

  const _ExplorePost({
    required this.id,
    required this.authorName,
    required this.handle,
    required this.avatarUrl,
    this.isVerified = false,
    required this.timeAgo,
    this.createdAt,
    this.location = '',
    required this.text,
    this.mediaUrl,
    this.videoUrl,
    required this.kind,
    this.tags = const [],
    this.likes = 0,
    this.comments = 0,
    this.authorProfile,
  });
}

/// ExploreScreen (Bottom Nav Tab 2 — Index 1)
/// Full social-media-style feed displaying live Supabase `barg_posts`,
/// `community_posts`, text posts, photos, and creator stories.
class ExploreScreen extends StatefulWidget {
  final bool isTabActive;

  const ExploreScreen({super.key, this.isTabActive = true});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen>
    with WidgetsBindingObserver {
  String _selectedFilter = 'All';
  static bool _hasValidPostMedia(String? url) {
    final trimmed = url?.trim() ?? '';
    if (trimmed.isEmpty) return false;
    return VyomNetworkImage.isNetworkReference(trimmed) ||
        trimmed.startsWith('assets/');
  }

  String? _selectedTag;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMoreBarg = true;
  int _bargOffset = 0;
  int _feedLoadRequestId = 0;
  RealtimeChannel? _bargProfilesChannel;
  Timer? _bargRefreshDebounce;
  String? _previousFirstPostId;
  Set<String> _userInterests = {};

  final ScrollController _scrollController = ScrollController();
  final List<_ExplorePost> _posts = [];
  List<Map<String, dynamic>> _creators = [];

  final Set<String> _likedIds = {};
  final Set<String> _initialLikedIds = {};
  final Map<String, int> _commentCountOverrides = {};
  final Set<String> _savedIds = {};
  final Set<String> _followingHandles = {};
  final Set<String> _hiddenUserIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    DatabaseService.instance.userControlsChanges.addListener(
      _onUserControlsChanged,
    );
    _loadExploreData();
    _bargProfilesChannel = DatabaseService.instance.subscribeToBargProfilesLive(
      _scheduleBargRefresh,
    );
  }

  void _onUserControlsChanged() {
    if (mounted && widget.isTabActive) {
      _loadExploreData(forceRefresh: true);
    }
  }

  void _scheduleBargRefresh() {
    _bargRefreshDebounce?.cancel();
    _bargRefreshDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _loadExploreData(forceRefresh: true);
    });
  }

  @override
  void didUpdateWidget(covariant ExploreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isTabActive && !oldWidget.isTabActive) {
      _loadExploreData();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.isTabActive) {
      _loadExploreData();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    DatabaseService.instance.userControlsChanges.removeListener(
      _onUserControlsChanged,
    );
    _bargRefreshDebounce?.cancel();
    _bargProfilesChannel?.unsubscribe();
    _scrollController.dispose();
    super.dispose();
  }

  String get _lastFirstPostPreferenceKey {
    final userId = DatabaseService.instance.currentUserId?.trim();
    final scope = userId == null || userId.isEmpty ? 'guest' : userId;
    return 'vyom_explore_last_first_v1_$scope';
  }

  List<String> _parseTags(dynamic raw) {
    final values = raw is List
        ? raw
        : raw is String
        ? raw.split(RegExp(r'[,#]'))
        : const <dynamic>[];
    return values
        .map((value) => value.toString().trim().replaceAll('#', ''))
        .where((value) => value.isNotEmpty && value.toLowerCase() != 'barg')
        .toList();
  }

  Future<void> _loadExplorePersonalization(
    String preferenceKey,
    int requestId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || requestId != _feedLoadRequestId) return;
      _previousFirstPostId = prefs.getString(preferenceKey);
    } catch (error) {
      debugPrint('Could not load Explore feed rotation state: $error');
    }

    final completeProfile =
        ProfileService.instance.cachedProfile ??
        await ProfileService.instance.loadCompleteProfile();
    if (!mounted || requestId != _feedLoadRequestId) return;
    _userInterests = (completeProfile?.interestProfile?.interests ?? const [])
        .map((interest) => interest.trim().toLowerCase())
        .where((interest) => interest.isNotEmpty)
        .toSet();
    if (_userInterests.isEmpty) {
      final legacyProfile = await DatabaseService.instance
          .fetchCurrentProfile();
      if (!mounted || requestId != _feedLoadRequestId) return;
      _userInterests = _parseTags(
        legacyProfile?['tags'] ?? legacyProfile?['interests'],
      ).map((interest) => interest.toLowerCase()).toSet();
    }
  }

  Future<void> _saveFirstPostId(
    String id,
    String preferenceKey, {
    int? requestId,
  }) async {
    if (requestId != null && requestId != _feedLoadRequestId) return;
    _previousFirstPostId = id;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (requestId != null && requestId != _feedLoadRequestId) return;
      final saved = await prefs.setString(preferenceKey, id);
      if (!saved) debugPrint('Could not save the first Explore post.');
    } catch (error) {
      debugPrint('Could not save the first Explore post: $error');
    }
  }

  void _onScroll() {
    if (_isLoading || _isLoadingMore || !_hasMoreBarg) return;
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 350) {
      _loadMoreBargPosts();
    }
  }

  Future<void> _loadExploreData({bool forceRefresh = false}) async {
    final requestId = ++_feedLoadRequestId;
    final preferenceKey = _lastFirstPostPreferenceKey;
    if (mounted) setState(() => _isLoading = true);
    try {
      await _loadExplorePersonalization(preferenceKey, requestId);
      if (!mounted || requestId != _feedLoadRequestId) return;
      final locationPermissionGranted =
          LocationService.instance.isNearbyDiscoveryAvailable;
      final results = await Future.wait([
        DatabaseService.instance.fetchBargPosts(limit: 50, offset: 0),
        locationPermissionGranted
            ? DatabaseService.instance.fetchNearbyCommunityPosts(
                radiusKm: LocationService.nearbyRadiusKm,
              )
            : DatabaseService.instance.fetchCommunityPosts(),
        DatabaseService.instance.fetchVyomReels(
          nearbyRadiusKm: locationPermissionGranted
              ? LocationService.nearbyRadiusKm
              : null,
        ),
        DatabaseService.instance.fetchBargProfiles(
          limit: 50,
          forceRefresh: forceRefresh,
        ),
        DatabaseService.instance.fetchDiscoverProfiles(
          nearbyRadiusKm: locationPermissionGranted
              ? LocationService.nearbyRadiusKm
              : null,
        ),
        DatabaseService.instance.fetchFollowingIds(),
        DatabaseService.instance.fetchLikedPostIds(),
        DatabaseService.instance.fetchSavedPostIds(),
        DatabaseService.instance.fetchBlockedAndMutedIds(),
      ]);

      final bargPosts = results[0] as List<Map<String, dynamic>>;
      final communityPosts = results[1] as List<Map<String, dynamic>>;
      final vyomReels = results[2] as List<Map<String, dynamic>>;
      final bargProfiles = results[3] as List<Map<String, dynamic>>;
      final realProfiles = results[4] as List<ProfileModel>;
      final followingIds = results[5] as Set<String>;
      final likedIds = results[6] as Set<String>;
      final savedIds = results[7] as Set<String>;
      final blockedIds = results[8] as Set<String>;

      if (!mounted || requestId != _feedLoadRequestId) return;

      final Map<String, ProfileModel> realProfileById = {
        for (final p in realProfiles) p.id: p,
      };
      final Map<String, ProfileModel> bargByUsername = {};
      for (final c in bargProfiles) {
        final uname = (c['barg_username']?.toString().trim() ?? '')
            .replaceFirst(RegExp(r'^@'), '')
            .toLowerCase();
        if (uname.isNotEmpty) {
          bargByUsername[uname] = DatabaseService.bargProfileToModel(c);
        }
      }

      final Map<String, List<_ExplorePost>> grouped = {};

      void addCandidate(String ownerKey, _ExplorePost post) {
        final key = ownerKey.trim().toLowerCase().isNotEmpty
            ? ownerKey.trim().toLowerCase()
            : post.id;
        grouped.putIfAbsent(key, () => []).add(post);
      }

      // 1. Live Signup Users' Community Posts (Images, Videos, Text)
      for (final c in communityPosts) {
        final id = 'comm_${c['id']?.toString() ?? grouped.length}';
        final title = c['title']?.toString().trim() ?? '';
        final content = c['content']?.toString().trim() ?? '';
        final combined = [title, content].where((s) => s.isNotEmpty).join('\n');
        final mediaUrl = communityPostMediaReference(c);
        final hasMedia = _hasValidPostMedia(mediaUrl);
        final mediaType = c['media_type']?.toString().toLowerCase();
        final isVideo =
            hasMedia &&
            (mediaType == 'video' ||
                (mediaType?.startsWith('video/') ?? false) ||
                mediaUrl.toLowerCase().endsWith('.mp4') ||
                mediaUrl.toLowerCase().endsWith('.mov') ||
                mediaUrl.toLowerCase().endsWith('.webm'));
        final rawTags = c['tags'];
        final tags = _parseTags(rawTags);
        if (tags.isEmpty) tags.add('Community');
        final authorName =
            c['author_name']?.toString().trim().isNotEmpty == true
            ? c['author_name'].toString().trim()
            : 'VYOM Member';
        final userId = c['user_id']?.toString().trim() ?? '';
        final ownerKey = userId.isNotEmpty ? userId : authorName;
        final authorAvatar = c['author_avatar']?.toString() ?? '';
        final resolvedProfile =
            (userId.isNotEmpty ? realProfileById[userId] : null) ??
            ProfileModel(
              id: userId.isNotEmpty ? userId : 'comm_user_$authorName',
              name: authorName,
              age: 25,
              profession: 'VYOM Member',
              location: 'India',
              imageUrl: authorAvatar,
              compatibilityMatch: 0,
              hasPersonalizedMatch: false,
              distanceMiles: 2.0,
              tags: tags,
              whyYouMatch: 'Active in VYOM Community.',
              bio: combined,
              zodiac: 'Libra',
              emotionalResonance: 90.0,
            );

        final createdAt = PostTimestampFormatter.parseUtcTimestamp(
          c['created_at'],
        );
        addCandidate(
          ownerKey,
          _ExplorePost(
            id: id,
            authorName: authorName,
            handle: c['circle_name']?.toString() ?? '@vyom',
            avatarUrl: authorAvatar,
            isVerified: resolvedProfile.isVerified,
            timeAgo: PostTimestampFormatter.formatRelative(createdAt),
            createdAt: createdAt,
            text: combined.isNotEmpty ? combined : 'Community update',
            mediaUrl: hasMedia ? mediaUrl : null,
            videoUrl: isVideo ? mediaUrl : null,
            kind: isVideo
                ? ExplorePostKind.video
                : (hasMedia ? ExplorePostKind.image : ExplorePostKind.text),
            tags: tags,
            likes: (c['likes_count'] as int?) ?? 0,
            comments: (c['comments_count'] as int?) ?? 0,
            authorProfile: resolvedProfile,
          ),
        );
      }

      // 2. Live Signup Users' Uploaded Vibe Reels & Videos
      for (final r in vyomReels) {
        final id = 'reel_${r['id']?.toString() ?? grouped.length}';
        final thumb = r['thumbnail_url']?.toString().trim() ?? '';
        final videoUrl =
            (r['object_key'] ?? r['video_url'])?.toString().trim() ?? '';
        final displayMedia = thumb.isNotEmpty ? thumb : videoUrl;
        if (!_hasValidPostMedia(displayMedia)) continue;
        final authorName =
            r['author_name']?.toString().trim().isNotEmpty == true
            ? r['author_name'].toString().trim()
            : 'VYOM Member';
        final caption =
            r['caption']?.toString().trim() ??
            r['prompt']?.toString().trim() ??
            '';
        final reelTags = _parseTags(
          r['interest_tags'] ?? r['tags'] ?? r['hashtags'] ?? r['category'],
        );
        if (reelTags.isEmpty) reelTags.addAll(['Vibe', 'Reel']);
        final userId = r['user_id']?.toString().trim() ?? '';
        final ownerKey = userId.isNotEmpty ? userId : authorName;
        final authorAvatar = r['author_avatar']?.toString() ?? '';
        final resolvedProfile =
            (userId.isNotEmpty ? realProfileById[userId] : null) ??
            ProfileModel(
              id: userId.isNotEmpty ? userId : 'reel_user_$authorName',
              name: authorName,
              age: 25,
              profession: 'VYOM Creator',
              location: 'India',
              imageUrl: authorAvatar,
              compatibilityMatch: 0,
              hasPersonalizedMatch: false,
              distanceMiles: 2.0,
              isVerified: true,
              tags: reelTags,
              whyYouMatch: 'Shares Vibe Reels on VYOM.',
              bio: caption,
              zodiac: 'Libra',
              emotionalResonance: 92.0,
            );

        final reelCreatedAt = PostTimestampFormatter.parseUtcTimestamp(
          r['created_at'],
        );
        addCandidate(
          ownerKey,
          _ExplorePost(
            id: id,
            authorName: authorName,
            handle: '@${authorName.toLowerCase().replaceAll(' ', '.')}',
            avatarUrl: authorAvatar,
            isVerified: true,
            timeAgo: PostTimestampFormatter.formatRelative(reelCreatedAt),
            createdAt: reelCreatedAt,
            text: caption.isNotEmpty ? caption : 'Shared a Vibe Reel',
            mediaUrl: displayMedia,
            videoUrl: videoUrl.isNotEmpty ? videoUrl : displayMedia,
            kind: ExplorePostKind.video,
            tags: reelTags,
            likes: (r['likes'] as int?) ?? 0,
            comments: (r['comments_count'] as int?) ?? 0,
            authorProfile: resolvedProfile,
          ),
        );
      }

      // 3. Live Supabase BARG Posts (Existing + Future Uploaded Images & Videos)
      for (final b in bargPosts) {
        final id = 'barg_${b['barg_id']?.toString() ?? grouped.length}';
        final media = DatabaseService.extractBargMedia(b);
        final fullName = b['barg_owner_full_name']?.toString().trim() ?? '';
        final rawUsername =
            b['barg_owner_username']?.toString().trim() ?? 'creator';
        final username = rawUsername.startsWith('@')
            ? rawUsername.substring(1)
            : rawUsername;
        final matchedProfile = bargByUsername[username.toLowerCase()];
        final author =
            matchedProfile?.name ??
            (fullName.isNotEmpty ? fullName : '@$username');
        final caption = b['barg_caption']?.toString().trim() ?? '';
        final rawType = (b['barg_type']?.toString() ?? '').toLowerCase();
        final isVideo = rawType == 'video' || media.videoUrl != null;
        final displayMedia = media.imageUrl ?? media.videoUrl;
        final kind = isVideo
            ? ExplorePostKind.video
            : (displayMedia != null
                  ? ExplorePostKind.image
                  : ExplorePostKind.text);
        final rawTags =
            b['barg_interest_tags'] ?? b['barg_hashtags'] ?? b['barg_tags'];
        final tags = _parseTags(rawTags);
        final creatorAvatar = matchedProfile?.imageUrl.isNotEmpty == true
            ? matchedProfile!.imageUrl
            : DatabaseService.bargProfileImageUrl(b);
        final postLocation = b['barg_location_name']?.toString().trim() ?? '';
        final resolvedBargProfile =
            matchedProfile ??
            ProfileModel(
              id: 'barg_${b['barg_owner_id'] ?? username}',
              name: author,
              username: username.isNotEmpty ? username : null,
              age: 0,
              profession: '@$username',
              location: '',
              imageUrl: creatorAvatar,
              compatibilityMatch: 0,
              hasPersonalizedMatch: false,
              distanceMiles: 0,
              isVerified: false,
              tags: tags.isNotEmpty ? tags : const ['Member'],
              whyYouMatch: 'VYOM community member.',
              bio: '',
              zodiac: '',
              emotionalResonance: 0,
              followersCount: DatabaseService.bargProfileToModel(b)
                  .followersCount,
              followingCount: DatabaseService.bargProfileToModel(b)
                  .followingCount,
            );

        final bargCreatedAt = PostTimestampFormatter.parseUtcTimestamp(
          b['barg_timestamp'] ?? b['created_at'],
        );
        addCandidate(
          username,
          _ExplorePost(
            id: id,
            authorName: author,
            handle: '@$username',
            avatarUrl: creatorAvatar,
            isVerified: resolvedBargProfile.isVerified,
            timeAgo: PostTimestampFormatter.formatRelative(bargCreatedAt),
            createdAt: bargCreatedAt,
            location: postLocation,
            text: caption.isNotEmpty ? caption : 'Shared a moment on VYOM ✨',
            mediaUrl: _hasValidPostMedia(displayMedia) ? displayMedia : null,
            videoUrl: _hasValidPostMedia(media.videoUrl)
                ? media.videoUrl
                : null,
            kind: kind,
            tags: tags,
            likes: (b['barg_likes_count'] as int?) ?? 0,
            comments: (b['barg_comments_count'] as int?) ?? 0,
            authorProfile: resolvedBargProfile,
          ),
        );
      }

      // Round-robin interleave by author so no single user's posts appear consecutively
      final List<_ExplorePost> interleaved = [];
      final queues = grouped.values.toList();
      var round = 0;
      while (true) {
        var addedAny = false;
        for (final q in queues) {
          if (round < q.length) {
            interleaved.add(q[round]);
            addedAny = true;
          }
        }
        if (!addedAny) break;
        round++;
      }
      final visiblePosts = interleaved
          .where((post) => !blockedIds.contains(post.authorProfile?.id ?? ''))
          .toList();
      final rankedPosts = ExploreFeedRanker.rank(
        items: visiblePosts,
        describe: (post) => ExploreRankingItem(
          id: post.id,
          creatorId: post.authorProfile?.id ?? post.handle,
          text: post.text,
          tags: post.tags,
          mediaUrl: post.videoUrl ?? post.mediaUrl ?? '',
        ),
        interests: _userInterests,
        previousFirstId: _previousFirstPostId,
      );
      if (!mounted || requestId != _feedLoadRequestId) return;

      setState(() {
        _creators = bargProfiles
            .where(
              (c) => !blockedIds.contains(
                DatabaseService.bargProfileToModel(c).id,
              ),
            )
            .toList();
        _followingHandles
          ..clear()
          ..addAll(followingIds);
        _likedIds
          ..clear()
          ..addAll(likedIds);
        _initialLikedIds
          ..clear()
          ..addAll(likedIds);
        _savedIds
          ..clear()
          ..addAll(savedIds);
        _hiddenUserIds
          ..clear()
          ..addAll(blockedIds);
        _bargOffset = bargPosts.length;
        _hasMoreBarg = bargPosts.length >= 50;
        _posts
          ..clear()
          ..addAll(rankedPosts);
      });
      if (rankedPosts.isNotEmpty) {
        await _saveFirstPostId(
          rankedPosts.first.id,
          preferenceKey,
          requestId: requestId,
        );
      }
    } catch (e) {
      if (requestId == _feedLoadRequestId) {
        debugPrint('Error loading Explore feed: $e');
      }
    } finally {
      if (mounted && requestId == _feedLoadRequestId) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadMoreBargPosts() async {
    if (_isLoadingMore || !_hasMoreBarg) return;
    final requestId = _feedLoadRequestId;
    setState(() => _isLoadingMore = true);
    try {
      final moreBarg = await DatabaseService.instance.fetchBargPosts(
        limit: 50,
        offset: _bargOffset,
      );
      if (!mounted || requestId != _feedLoadRequestId) return;
      if (moreBarg.isEmpty) {
        setState(() => _hasMoreBarg = false);
        return;
      }
      final existingIds = _posts.map((p) => p.id).toSet();
      final bargByUsername = <String, ProfileModel>{};
      for (final row in _creators) {
        final username = (row['barg_username']?.toString().trim() ?? '')
            .replaceFirst(RegExp(r'^@'), '')
            .toLowerCase();
        if (username.isNotEmpty) {
          bargByUsername[username] = DatabaseService.bargProfileToModel(row);
        }
      }
      final Map<String, List<_ExplorePost>> grouped = {};
      for (final b in moreBarg) {
        final id = 'barg_${b['barg_id']?.toString() ?? ''}';
        if (id == 'barg_' || existingIds.contains(id)) continue;
        final media = DatabaseService.extractBargMedia(b);
        final fullName = b['barg_owner_full_name']?.toString().trim() ?? '';
        final rawUsername =
            b['barg_owner_username']?.toString().trim() ?? 'creator';
        final username = rawUsername.startsWith('@')
            ? rawUsername.substring(1)
            : rawUsername;
        final matchedProfile = bargByUsername[username.toLowerCase()];
        final author =
            matchedProfile?.name ??
            (fullName.isNotEmpty ? fullName : '@$username');
        final caption = b['barg_caption']?.toString().trim() ?? '';
        final rawType = (b['barg_type']?.toString() ?? '').toLowerCase();
        final isVideo = rawType == 'video' || media.videoUrl != null;
        final displayMedia = media.imageUrl ?? media.videoUrl;
        final kind = isVideo
            ? ExplorePostKind.video
            : (displayMedia != null
                  ? ExplorePostKind.image
                  : ExplorePostKind.text);
        final tags = _parseTags(
          b['barg_interest_tags'] ?? b['barg_hashtags'] ?? b['barg_tags'],
        );
        final creatorAvatar = matchedProfile?.imageUrl.isNotEmpty == true
            ? matchedProfile!.imageUrl
            : DatabaseService.bargProfileImageUrl(b);
        final profileId =
            matchedProfile?.id ?? 'barg_${b['barg_owner_id'] ?? username}';
        if (_hiddenUserIds.contains(profileId)) continue;
        final authorProfile =
            matchedProfile ??
            ProfileModel(
              id: profileId,
              name: author,
              age: 0,
              profession: '@$username',
              location: '',
              imageUrl: creatorAvatar,
              compatibilityMatch: 0,
              hasPersonalizedMatch: false,
              distanceMiles: 0,
              isVerified: false,
              tags: tags.isNotEmpty ? tags : const ['Member'],
              whyYouMatch: 'VYOM community member.',
              bio: '',
              zodiac: '',
              emotionalResonance: 0,
            );

        grouped
            .putIfAbsent(username.toLowerCase(), () => [])
            .add(
              _ExplorePost(
                id: id,
                authorName: author,
                handle: '@$username',
                avatarUrl: creatorAvatar,
                timeAgo: 'Recent',
                location: b['barg_location_name']?.toString().trim() ?? '',
                text: caption.isNotEmpty
                    ? caption
                    : 'Shared a moment on VYOM ✨',
                mediaUrl: displayMedia,
                kind: kind,
                tags: tags,
                likes: (b['barg_likes_count'] as int?) ?? 0,
                comments: (b['barg_comments_count'] as int?) ?? 0,
                isVerified: authorProfile.isVerified,
                authorProfile: authorProfile,
              ),
            );
      }

      final List<_ExplorePost> interleaved = [];
      final queues = grouped.values.toList();
      var round = 0;
      while (true) {
        var addedAny = false;
        for (final q in queues) {
          if (round < q.length) {
            interleaved.add(q[round]);
            addedAny = true;
          }
        }
        if (!addedAny) break;
        round++;
      }
      final rankedMore = ExploreFeedRanker.rank(
        items: interleaved,
        describe: (post) => ExploreRankingItem(
          id: post.id,
          creatorId: post.authorProfile?.id ?? post.handle,
          text: post.text,
          tags: post.tags,
          mediaUrl: post.videoUrl ?? post.mediaUrl ?? '',
        ),
        interests: _userInterests,
      );
      if (!mounted || requestId != _feedLoadRequestId) return;

      setState(() {
        _bargOffset += moreBarg.length;
        _hasMoreBarg = moreBarg.length >= 50;
        _posts.addAll(rankedMore);
      });
    } catch (error) {
      if (requestId == _feedLoadRequestId) {
        debugPrint('Error loading more Explore posts: $error');
      }
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  List<_ExplorePost> get _filteredPosts {
    Iterable<_ExplorePost> base = _posts;
    if (_selectedTag != null && _selectedTag!.isNotEmpty) {
      final tagLower = _selectedTag!.toLowerCase();
      base = base.where((p) => p.tags.any((t) => t.toLowerCase() == tagLower));
    }
    if (_selectedFilter == 'Photos') {
      return base.where((p) => p.kind == ExplorePostKind.image).toList();
    }
    if (_selectedFilter == 'Videos') {
      return base.where((p) => p.kind == ExplorePostKind.video).toList();
    }
    if (_selectedFilter == 'Text') {
      return base.where((p) => p.kind == ExplorePostKind.text).toList();
    }
    return base.toList();
  }

  String? _heartBurstPostId;

  Future<void> _triggerDoubleTapLike(String id) async {
    HapticFeedback.lightImpact();
    setState(() => _heartBurstPostId = id);
    Future.delayed(const Duration(milliseconds: 650), () {
      if (mounted && _heartBurstPostId == id) {
        setState(() => _heartBurstPostId = null);
      }
    });
    if (!_likedIds.contains(id)) {
      await _toggleLike(id);
    }
  }

  Future<void> _toggleLike(String id) async {
    HapticFeedback.lightImpact();
    final nowLiked = !_likedIds.contains(id);
    setState(() {
      if (nowLiked) {
        _likedIds.add(id);
      } else {
        _likedIds.remove(id);
      }
    });
    final ok = await DatabaseService.instance.toggleExplorePostLike(
      id,
      nowLiked,
    );
    if (!ok && mounted) {
      // Rollback optimistic update on failure
      setState(() {
        if (nowLiked) {
          _likedIds.remove(id);
        } else {
          _likedIds.add(id);
        }
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not update like. Please try again.'),
          ),
        );
    }
  }

  Future<void> _toggleSave(String id) async {
    HapticFeedback.lightImpact();
    final nowSaved = !_savedIds.contains(id);
    setState(() {
      if (nowSaved) {
        _savedIds.add(id);
      } else {
        _savedIds.remove(id);
      }
    });
    final ok = await DatabaseService.instance.togglePostBookmark(id, nowSaved);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        if (nowSaved) {
          _savedIds.remove(id);
        } else {
          _savedIds.add(id);
        }
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not save post. Please try again.'),
          ),
        );
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(nowSaved ? 'Post saved!' : 'Removed from saved posts'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openCommentsSheet(_ExplorePost post) {
    final ctrl = TextEditingController();
    List<Map<String, dynamic>>? loadedComments;
    bool loading = true;
    bool fetchStarted = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: ThemeController.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!fetchStarted) {
            fetchStarted = true;
            DatabaseService.instance
                .fetchExploreComments(post.id)
                .then((rows) {
                  if (ctx.mounted) {
                    setSheetState(() {
                      loadedComments = rows;
                      loading = false;
                    });
                  }
                })
                .catchError((_) {
                  if (ctx.mounted) {
                    setSheetState(() {
                      loadedComments = [];
                      loading = false;
                    });
                  }
                });
          }
          final commentsList = loadedComments ?? [];
          final displayCount = _commentCountOverrides[post.id] ?? post.comments;
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              left: 18,
              right: 18,
              top: 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Comments (${formatCompactCount(commentsList.length > displayCount ? commentsList.length : displayCount)})',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: ThemeController.textColor(ctx),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const Divider(),
                if (loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primaryRose,
                      ),
                    ),
                  )
                else if (commentsList.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: Text(
                        'No comments yet. Be the first to comment!',
                        style: TextStyle(
                          color: context.vyomColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: commentsList.length,
                      itemBuilder: (_, idx) {
                        final c = commentsList[idx];
                        final name =
                            c['author_name']?.toString().trim().isNotEmpty ==
                                true
                            ? c['author_name'].toString().trim()
                            : 'User';
                        final text = c['content']?.toString() ?? '';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 14,
                                backgroundColor: context.vyomColors.primarySoft,
                                child: Text(
                                  name[0].toUpperCase(),
                                  style: TextStyle(
                                    color: context.vyomColors.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                        color: context.vyomColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      text,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: context.vyomColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        decoration: InputDecoration(
                          hintText: 'Write a thoughtful comment...',
                          filled: true,
                          fillColor: context.vyomColors.surfaceSecondary,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(100),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () async {
                        final t = ctrl.text.trim();
                        if (t.isEmpty) return;
                        ctrl.clear();
                        final myName = await DatabaseService.instance
                            .currentUserDisplayName();
                        setSheetState(() {
                          loadedComments = [
                            ...(loadedComments ?? []),
                            {'author_name': myName, 'content': t},
                          ];
                        });
                        final ok = await DatabaseService.instance
                            .addExploreComment(post.id, t);
                        if (ok && mounted) {
                          final currentCount =
                              _commentCountOverrides[post.id] ?? post.comments;
                          setState(() {
                            _commentCountOverrides[post.id] = currentCount + 1;
                          });
                        } else if (!ok) {
                          setSheetState(() {
                            if (loadedComments != null &&
                                loadedComments!.isNotEmpty) {
                              loadedComments = loadedComments!.sublist(
                                0,
                                loadedComments!.length - 1,
                              );
                            }
                          });
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not post comment. Please try again.',
                                ),
                              ),
                            );
                          }
                        }
                      },
                      icon: Icon(
                        Icons.send_rounded,
                        color: context.vyomColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final posts = _filteredPosts;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomAppBar(
        title: 'Explore',
        onFilterTap: () => setState(() => _selectedFilter = 'All'),
        onAvatarTap: () => Navigator.pushNamed(context, RouteNames.profile),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'explore_create_post_fab',
        backgroundColor: AppColors.primaryRose,
        foregroundColor: Colors.white,
        onPressed: () async {
          final created = await Navigator.pushNamed(
            context,
            RouteNames.createPost,
          );
          if (created == true && mounted) {
            _loadExploreData(forceRefresh: true);
          }
        },
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: const Text(
          'Post',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.primaryRose,
        onRefresh: () => _loadExploreData(forceRefresh: true),
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            // 1. Creators & Stories Strip
            SliverToBoxAdapter(child: _buildStoriesStrip()),

            // 2. Quick "What's on your mind?" Composer Card
            SliverToBoxAdapter(child: _buildComposerPrompt()),

            // 3. Filter Pills (All, Photos, Videos, Text)
            SliverToBoxAdapter(child: _buildFilterBar()),

            if (_isLoading && posts.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: const [
                      VyomSkeletonBox(height: 220),
                      SizedBox(height: 14),
                      VyomSkeletonBox(height: 220),
                    ],
                  ),
                ),
              )
            else if (_isLoading)
              const SliverToBoxAdapter(
                child: LinearProgressIndicator(
                  color: AppColors.primaryRose,
                  backgroundColor: Color(0xFFFDF0F4),
                  minHeight: 2,
                ),
              ),

            if (!_isLoading && posts.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.explore_off_outlined,
                          size: 46,
                          color: ThemeController.subtextColor(context),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No matching posts found',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: ThemeController.textColor(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Try clearing your active filter or hashtag.',
                          style: TextStyle(
                            fontSize: 13,
                            color: ThemeController.subtextColor(context),
                          ),
                        ),
                        if (_selectedFilter != 'All' ||
                            _selectedTag != null) ...[
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: () {
                              setState(() {
                                _selectedFilter = 'All';
                                _selectedTag = null;
                              });
                            },
                            icon: const Icon(Icons.clear_all_rounded, size: 18),
                            label: const Text('Clear Filters'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              )
            else
              // 4. Social Media Feed Posts (Full-width edge-to-edge layout)
              SliverPadding(
                padding: const EdgeInsets.only(top: 4, bottom: 90),
                sliver: SliverList.separated(
                  itemCount: posts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _buildSocialPostCard(posts[index]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoriesStrip() {
    final items = _creators.map((row) {
      final profile = DatabaseService.bargProfileToModel(row);
      return (
        name: profile.name,
        avatar: profile.imageUrl,
        badge: profile.profession,
        profile: profile,
      );
    }).toList();

    if (items.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 104,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final st = items[index];
          return GestureDetector(
            onTap: () => Navigator.pushNamed(
              context,
              RouteNames.profileDetail,
              arguments: st.profile,
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.vyomColors.primary,
                      width: 2.0,
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: context.vyomColors.surface,
                      shape: BoxShape.circle,
                    ),
                    child: ClipOval(
                      child: VyomNetworkImage(
                        imageUrl: st.avatar,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        memCacheWidth: 140,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: 62,
                  child: Text(
                    st.name.split(' ').first,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: context.vyomColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildComposerPrompt() {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: InkWell(
        onTap: () async {
          final created = await Navigator.pushNamed(
            context,
            RouteNames.createPost,
          );
          if (created == true && mounted) {
            _loadExploreData(forceRefresh: true);
          }
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: context.vyomColors.surface,
            border: Border(
              top: BorderSide(color: context.vyomColors.divider),
              bottom: BorderSide(color: context.vyomColors.divider),
            ),
          ),
          child: Row(
            children: [
              ClipOval(
                child: VyomNetworkImage(
                  imageUrl:
                      ProfileService.instance.cachedProfile?.media.isNotEmpty ==
                          true
                      ? ProfileService
                            .instance
                            .cachedProfile!
                            .media
                            .first
                            .storageReference
                      : AssetConstants.userAvatar,
                  width: 34,
                  height: 34,
                  fit: BoxFit.cover,
                  memCacheWidth: 100,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Share a photo, thought, or moment...',
                  style: TextStyle(
                    fontSize: 13,
                    color: context.vyomColors.textSecondary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: context.vyomColors.primarySoft,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.image_outlined,
                      size: 15,
                      color: context.vyomColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Create',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: context.vyomColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    const filters = ['All', 'Photos', 'Videos', 'Text'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            if (_selectedTag != null)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InputChip(
                  label: Text(
                    '#$_selectedTag',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  backgroundColor: const Color(0xFF1F161A),
                  deleteIconColor: Colors.white,
                  onDeleted: () => setState(() => _selectedTag = null),
                ),
              ),
            ...filters.map((f) {
              final selected = _selectedFilter == f;
              final cardCol = ThemeController.cardColor(context);
              final borderCol = ThemeController.borderColor(context);
              final subCol = ThemeController.subtextColor(context);
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  onTap: () {
                    setState(() => _selectedFilter = f);
                    if (_scrollController.hasClients &&
                        _scrollController.offset > 80) {
                      _scrollController.animateTo(
                        0,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  },
                  borderRadius: BorderRadius.circular(100),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.primaryRose : cardCol,
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(
                        color: selected ? AppColors.primaryRose : borderCol,
                      ),
                    ),
                    child: Text(
                      f,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : subCol,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  void _openAuthorProfile(_ExplorePost post) {
    final profile =
        post.authorProfile ??
        ProfileModel(
          id: post.handle,
          name: post.authorName,
          age: 25,
          profession: post.handle,
          location: post.location.isNotEmpty ? post.location : 'India',
          imageUrl: post.avatarUrl,
          compatibilityMatch: 0,
          hasPersonalizedMatch: false,
          distanceMiles: 2.0,
          isVerified: post.isVerified,
          tags: post.tags,
          whyYouMatch: 'Shared interests on VYOM Explore.',
          bio: post.text,
          zodiac: 'Libra',
          emotionalResonance: 90.0,
        );
    Navigator.pushNamed(context, RouteNames.profileDetail, arguments: profile);
  }

  Future<void> _toggleFollow(_ExplorePost post) async {
    final targetId = post.authorProfile?.id ?? post.handle;
    if (targetId.isEmpty) return;
    final wasFollowing = _followingHandles.contains(targetId);
    setState(() {
      if (wasFollowing) {
        _followingHandles.remove(targetId);
      } else {
        _followingHandles.add(targetId);
      }
    });
    final ok = wasFollowing
        ? await DatabaseService.instance.unfollowUser(targetId)
        : await DatabaseService.instance.followUser(targetId);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        if (wasFollowing) {
          _followingHandles.add(targetId);
        } else {
          _followingHandles.remove(targetId);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            DatabaseService.instance.currentUserId == null
                ? 'Please sign in to follow users'
                : 'Could not update follow status. Please try again.',
          ),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasFollowing
              ? 'Unfollowed ${post.authorName}'
              : 'Following ${post.authorName}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _handleOwnPostAction(_ExplorePost post, String action) async {
    final isVideo = post.id.startsWith('reel_');
    final rawId = post.id.startsWith('comm_')
        ? post.id.substring(5)
        : (post.id.startsWith('reel_') ? post.id.substring(5) : post.id);

    if (action == 'edit') {
      final ctrl = TextEditingController(text: post.text);
      final saved = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Edit Post'),
          content: TextField(
            controller: ctrl,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Caption / Content'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (saved != true) return;
      final ok = await DatabaseService.instance.updateOwnPost(
        rawId: rawId,
        isVideo: isVideo,
        title: ctrl.text,
        content: ctrl.text,
      );
      if (mounted) {
        if (ok) _loadExploreData();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? 'Post updated!' : 'Could not update post'),
          ),
        );
      }
    } else if (action == 'private' || action == 'public') {
      final nextPrivate = action == 'private';
      final ok = await DatabaseService.instance.setOwnPostPrivacy(
        rawId: rawId,
        isVideo: isVideo,
        isPrivate: nextPrivate,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? (nextPrivate
                        ? 'Post set to Private 🔒'
                        : 'Post set to Public 🌐')
                  : 'Could not update privacy',
            ),
          ),
        );
      }
    } else if (action == 'delete') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete Post?'),
          content: const Text('This post will be permanently deleted.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(
                'Delete',
                style: TextStyle(color: AppColors.error),
              ),
            ),
          ],
        ),
      );
      if (confirm != true) return;
      final ok = await DatabaseService.instance.deleteOwnPost(
        rawId: rawId,
        isVideo: isVideo,
      );
      if (mounted) {
        if (ok) setState(() => _posts.removeWhere((p) => p.id == post.id));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? 'Post deleted' : 'Could not delete post'),
          ),
        );
      }
    }
  }

  Widget _buildSocialPostCard(_ExplorePost post) {
    final isLiked = _likedIds.contains(post.id);
    final isSaved = _savedIds.contains(post.id);
    final followKey = post.authorProfile?.id ?? post.handle;
    final isFollowing = _followingHandles.contains(followKey);
    final canFollowAuthor = DatabaseService.instance.isFollowableUserId(
      followKey,
    );
    final myId = DatabaseService.instance.currentUserId;
    final isOwnPost =
        myId != null &&
        post.authorProfile?.id == myId &&
        (post.id.startsWith('comm_') || post.id.startsWith('reel_'));

    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final textCol = ThemeController.textColor(context);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardCol,
        border: Border(
          top: BorderSide(color: borderCol),
          bottom: BorderSide(color: borderCol),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author Header (Tap avatar or name to open profile)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _openAuthorProfile(post),
                    child: Row(
                      children: [
                        ClipOval(
                          child: VyomNetworkImage(
                            imageUrl: post.avatarUrl,
                            width: 40,
                            height: 40,
                            fit: BoxFit.cover,
                            memCacheWidth: 140,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      post.authorName,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: textCol,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (post.isVerified) ...[
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.verified,
                                      size: 14,
                                      color: Color(0xFF1E88E5),
                                    ),
                                  ],
                                ],
                              ),
                              Builder(
                                builder: (context) {
                                  final timestamp = post.createdAt != null
                                      ? PostTimestampFormatter.formatRelative(
                                          post.createdAt,
                                        )
                                      : post.timeAgo;
                                  final fullTimestamp =
                                      PostTimestampFormatter.formatFullLocal(
                                        post.createdAt,
                                      );
                                  final subtitle = [
                                    post.handle,
                                    if (timestamp.isNotEmpty) timestamp,
                                    if (post.location.isNotEmpty) post.location,
                                  ].join(' • ');
                                  return GestureDetector(
                                    onLongPress: fullTimestamp.isEmpty
                                        ? null
                                        : () => ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Published $fullTimestamp',
                                                  ),
                                                  duration: const Duration(
                                                    seconds: 2,
                                                  ),
                                                ),
                                              ),
                                    child: Text(
                                      subtitle,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF8C7D84),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (isOwnPost)
                  PopupMenuButton<String>(
                    icon: const Icon(
                      Icons.more_vert,
                      size: 20,
                      color: Color(0xFF5D4D54),
                    ),
                    onSelected: (action) => _handleOwnPostAction(post, action),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Edit Post'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'private',
                        child: Row(
                          children: [
                            Icon(Icons.lock_outline_rounded, size: 18),
                            SizedBox(width: 8),
                            Text('Make Private'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'public',
                        child: Row(
                          children: [
                            Icon(Icons.public_rounded, size: 18),
                            SizedBox(width: 8),
                            Text('Make Public'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppColors.error,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Delete Post',
                              style: TextStyle(color: AppColors.error),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                else if (canFollowAuthor)
                  InkWell(
                    onTap: () => _toggleFollow(post),
                    borderRadius: BorderRadius.circular(100),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isFollowing
                            ? context.vyomColors.primary
                            : context.vyomColors.primarySoft,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        isFollowing ? 'Following' : 'Follow',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isFollowing
                              ? context.vyomColors.textOnPrimary
                              : context.vyomColors.primary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Post Text Content
          if (post.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
              child: Text(
                post.text,
                style: TextStyle(fontSize: 13.5, color: textCol, height: 1.4),
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
              ),
            ),

          // Clickable Hashtag Pills
          if (post.tags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: post.tags.map((t) {
                  final isActiveTag =
                      _selectedTag?.toLowerCase() == t.toLowerCase();
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedTag = isActiveTag ? null : t;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isActiveTag
                            ? context.vyomColors.primary
                            : context.vyomColors.primarySoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '#$t',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isActiveTag
                              ? context.vyomColors.textOnPrimary
                              : context.vyomColors.primary,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

          // Media Image / Inline Video Player (never reserve blank space for text-only posts)
          if (post.kind == ExplorePostKind.video &&
              _hasValidPostMedia(post.videoUrl))
            Stack(
              alignment: Alignment.center,
              children: [
                _ExploreInlineVideoPlayer(
                  videoUrl: post.videoUrl!,
                  thumbnailUrl: _hasValidPostMedia(post.mediaUrl)
                      ? post.mediaUrl
                      : null,
                  onDoubleTap: () => _triggerDoubleTapLike(post.id),
                  onOpenFull: () =>
                      Navigator.pushNamed(context, RouteNames.vibe),
                ),
                if (_heartBurstPostId == post.id)
                  IgnorePointer(
                    child: Icon(
                      Icons.favorite_rounded,
                      size: 84,
                      color: context.vyomColors.primary,
                    ),
                  ),
              ],
            )
          else if (_hasValidPostMedia(post.mediaUrl))
            GestureDetector(
              onDoubleTap: () => _triggerDoubleTapLike(post.id),
              onTap: post.kind == ExplorePostKind.video
                  ? () => Navigator.pushNamed(context, RouteNames.vibe)
                  : null,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AspectRatio(
                    aspectRatio: 4 / 3,
                    child: VyomNetworkImage(
                      imageUrl: post.mediaUrl!,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      memCacheWidth: 800,
                    ),
                  ),
                  if (post.kind == ExplorePostKind.video &&
                      _heartBurstPostId != post.id)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        size: 34,
                        color: Colors.white,
                      ),
                    ),
                  if (_heartBurstPostId == post.id)
                    IgnorePointer(
                      child: Icon(
                        Icons.favorite_rounded,
                        size: 84,
                        color: context.vyomColors.primary,
                      ),
                    ),
                ],
              ),
            ),

          // Engagement Action Bar (Like, Comment, Share, Bookmark)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: () => _toggleLike(post.id),
                  icon: Icon(
                    isLiked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 20,
                    color: isLiked
                        ? context.vyomColors.primary
                        : context.vyomColors.textSecondary,
                  ),
                  label: Text(
                    formatCompactCount(
                      (post.likes +
                              (isLiked ? 1 : 0) -
                              (_initialLikedIds.contains(post.id) ? 1 : 0))
                          .clamp(0, 999999999),
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isLiked
                          ? context.vyomColors.primary
                          : context.vyomColors.textSecondary,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _openCommentsSheet(post),
                  icon: Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 19,
                    color: context.vyomColors.textSecondary,
                  ),
                  label: Text(
                    formatCompactCount(
                      _commentCountOverrides[post.id] ?? post.comments,
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: context.vyomColors.textSecondary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    final shareText =
                        '${post.authorName}: ${post.text}\nhttps://www.vyomsocial.com/post/${post.id}';
                    Clipboard.setData(ClipboardData(text: shareText));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Post link copied to share!'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.share_outlined,
                    size: 19,
                    color: context.vyomColors.textSecondary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => _toggleSave(post.id),
                  icon: Icon(
                    isSaved
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    size: 21,
                    color: isSaved
                        ? context.vyomColors.primary
                        : context.vyomColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lightweight inline video player for Explore feed video posts.
class _ExploreInlineVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final String? thumbnailUrl;
  final VoidCallback onDoubleTap;
  final VoidCallback onOpenFull;

  const _ExploreInlineVideoPlayer({
    required this.videoUrl,
    this.thumbnailUrl,
    required this.onDoubleTap,
    required this.onOpenFull,
  });

  @override
  State<_ExploreInlineVideoPlayer> createState() =>
      _ExploreInlineVideoPlayerState();
}

class _ExploreInlineVideoPlayerState extends State<_ExploreInlineVideoPlayer> {
  VideoPlayerController? _controller;
  Timer? _accessRefreshTimer;
  StreamSubscription<String>? _blockedUserSubscription;
  bool _initialized = false;
  bool _isPlaying = false;
  bool _isMuted = false;
  bool _accessRevoked = false;
  bool _refreshingVideo = false;

  @override
  void initState() {
    super.initState();
    final service = StorageMediaService.instance;
    final ownerId = service.ownerIdForReference(widget.videoUrl);
    if (ownerId != null) {
      _blockedUserSubscription = service.blockedUsers.listen((blockedUserId) {
        if (blockedUserId == ownerId) _stopProtectedVideo();
      });
    }
  }

  @override
  void dispose() {
    _accessRefreshTimer?.cancel();
    _blockedUserSubscription?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_accessRevoked) return;
    if (_controller == null) {
      try {
        final playbackUrl = await StorageMediaService.instance
            .resolvePlaybackUrl(widget.videoUrl);
        final ctrl = VideoPlayerController.networkUrl(Uri.parse(playbackUrl));
        _controller = ctrl;
        await ctrl.initialize();
        await ctrl.setLooping(true);
        await ctrl.play();
        if (mounted) {
          setState(() {
            _initialized = true;
            _isPlaying = true;
          });
          _startAccessRefresh();
        }
      } catch (_) {
        widget.onOpenFull();
      }
      return;
    }

    if (_controller!.value.isPlaying) {
      await _controller!.pause();
      if (mounted) setState(() => _isPlaying = false);
    } else {
      await _controller!.play();
      if (mounted) setState(() => _isPlaying = true);
    }
  }

  void _startAccessRefresh() {
    if (!StorageMediaService.instance.isProtectedReference(widget.videoUrl)) {
      return;
    }
    _accessRefreshTimer?.cancel();
    _accessRefreshTimer = Timer.periodic(
      StorageMediaService.playbackRefreshInterval,
      (_) => _refreshProtectedVideo(),
    );
  }

  Future<void> _refreshProtectedVideo() async {
    final current = _controller;
    if (_refreshingVideo || current == null || _accessRevoked) return;
    _refreshingVideo = true;
    try {
      final refreshed = await StorageMediaService.instance
          .refreshVideoController(source: widget.videoUrl, current: current);
      if (!mounted || current != _controller || _accessRevoked) {
        await refreshed.dispose();
        return;
      }
      setState(() => _controller = refreshed);
      await current.dispose();
    } catch (error) {
      debugPrint('Protected Explore video access refresh failed: $error');
      await _stopProtectedVideo();
    } finally {
      _refreshingVideo = false;
    }
  }

  Future<void> _stopProtectedVideo() async {
    _accessRefreshTimer?.cancel();
    _accessRevoked = true;
    final current = _controller;
    _controller = null;
    if (mounted) {
      setState(() {
        _initialized = false;
        _isPlaying = false;
      });
    }
    if (current != null) {
      await current.pause();
      await current.dispose();
    }
  }

  void _toggleMute() {
    if (_controller == null) return;
    final next = !_isMuted;
    _controller!.setVolume(next ? 0.0 : 1.0);
    setState(() => _isMuted = next);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTap: widget.onDoubleTap,
      onTap: _togglePlay,
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (_initialized && _controller != null)
              FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: _controller!.value.size.width,
                  height: _controller!.value.size.height,
                  child: VideoPlayer(_controller!),
                ),
              )
            else if (widget.thumbnailUrl != null &&
                widget.thumbnailUrl!.isNotEmpty)
              VyomNetworkImage(
                imageUrl: widget.thumbnailUrl!,
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.cover,
                memCacheWidth: 800,
              )
            else
              Container(color: Colors.black87),
            if (!_isPlaying)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  size: 34,
                  color: Colors.white,
                ),
              ),
            if (_initialized)
              Positioned(
                bottom: 10,
                right: 10,
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: _toggleMute,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isMuted
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: widget.onOpenFull,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.open_in_full_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
