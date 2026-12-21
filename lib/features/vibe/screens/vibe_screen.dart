import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import '../../../core/ai/compatibility_match_service.dart';
import '../../../models/profile_model.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/services/storage_media_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/count_formatter.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../core/widgets/navigation/custom_app_bar.dart';
import '../services/vibe_feed_ranker.dart';

/// VYOM Vibe Feed Item Model
class VibeItem {
  final String id;
  final String userName;
  final int age;
  final String creatorId;
  final String profession;
  final String location;
  final int compatibility;
  final String prompt;
  final String audioTrack;
  final String avatarUrl;
  final String? thumbnailUrl;
  final String? videoUrl;
  final List<String> interestTags;
  int likes;
  int comments;
  bool isLiked;
  final Color fallbackColor;
  final ProfileModel? authorProfile;

  VibeItem({
    required this.id,
    required this.userName,
    required this.age,
    required this.creatorId,
    required this.profession,
    required this.location,
    required this.compatibility,
    required this.prompt,
    required this.audioTrack,
    required this.avatarUrl,
    this.thumbnailUrl,
    this.videoUrl,
    this.interestTags = const [],
    required this.likes,
    required this.comments,
    this.isLiked = false,
    required this.fallbackColor,
    this.authorProfile,
  });
}

/// Vibe Screen (5th Main Bottom Navigation Tab)
/// Immersive vertical video feed designed with VYOM Velvet & Rose design tokens.
class VibeScreen extends StatefulWidget {
  final bool isTabActive;
  final List<VibeItem>? initialUserVibes;
  final int initialIndex;
  final String? scopedUserName;

  const VibeScreen({
    super.key,
    this.isTabActive = true,
    this.initialUserVibes,
    this.initialIndex = 0,
    this.scopedUserName,
  });

  @override
  State<VibeScreen> createState() => _VibeScreenState();
}

class _VibeScreenState extends State<VibeScreen> with WidgetsBindingObserver {
  late final PageController _pageController;
  bool _appInBackground = false;
  bool _isLoading = true;
  String? _loadError;
  bool _videosOnly = false;
  int _currentIndex = 0;
  int _feedLoadRequestId = 0;
  RealtimeChannel? _bargProfilesChannel;
  Timer? _bargRefreshDebounce;
  bool _isPlaying = true;
  bool _isMuted = false;
  bool _userControlsNeedRefresh = false;
  bool _showHeartBurst = false;
  String _selectedCategory = 'For You';
  final Set<String> _expandedCaptionIds = {};
  final Set<String> _savedReelIds = {};
  final Set<String> _pendingLikeIds = {};

  final List<String> _categories = const [
    'For You',
    'Trending',
    'SoulMatch',
    'Nearby',
  ];

  final List<VibeItem> _vibes = [];
  List<VibeItem> _allCandidates = [];
  Set<String> _userInterests = {};
  String _userCity = '';
  Map<String, double> _tagAffinity = {};
  final Set<String> _seenIds = {};
  String? _lastDisplayedVibeId;
  final Map<String, VideoPlayerController> _preloadedControllers = {};
  final Set<String> _preloadedReady = {};
  Timer? _protectedVideoRefreshTimer;
  StreamSubscription<String>? _blockedUserSubscription;
  bool _refreshingProtectedPreloads = false;
  DateTime _pageEnteredAt = DateTime.now();
  DateTime? _lastResumeRefreshAt;
  final Random _rng = Random();

  static const String _prefAffinityKey = 'vyom_vibe_tag_affinity_v1';
  static const String _prefSeenKey = 'vyom_vibe_seen_ids_v1';
  static const String _prefLastShownKey = 'vyom_vibe_last_shown_v1';
  static const String _prefMutedKey = 'vyom_vibe_muted_v1';

  String get _userScope {
    final userId = DatabaseService.instance.currentUserId?.trim();
    return userId == null || userId.isEmpty ? 'guest' : userId;
  }

  String get _scopedAffinityKey => '${_prefAffinityKey}_$_userScope';
  String get _scopedSeenKey => '${_prefSeenKey}_$_userScope';
  String get _scopedLastShownKey => '${_prefLastShownKey}_$_userScope';

  @override
  void initState() {
    super.initState();
    final scoped = widget.initialUserVibes;
    final startIdx = (scoped != null && scoped.isNotEmpty)
        ? widget.initialIndex.clamp(0, scoped.length - 1)
        : 0;
    _currentIndex = startIdx;
    _pageController = PageController(initialPage: startIdx);
    WidgetsBinding.instance.addObserver(this);
    _blockedUserSubscription = StorageMediaService.instance.blockedUsers.listen(
      _removeBlockedPreloads,
    );
    DatabaseService.instance.userControlsChanges.addListener(
      _onUserControlsChanged,
    );
    _protectedVideoRefreshTimer = Timer.periodic(
      StorageMediaService.playbackRefreshInterval,
      (_) => _refreshProtectedPreloads(),
    );
    _loadLiveVibes();
    _bargProfilesChannel = DatabaseService.instance.subscribeToBargProfilesLive(
      _scheduleBargRefresh,
    );
  }

  void _scheduleBargRefresh() {
    _bargRefreshDebounce?.cancel();
    _bargRefreshDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _loadLiveVibes(forceRefresh: true);
    });
  }

  void _onUserControlsChanged() {
    _userControlsNeedRefresh = true;
    if (mounted && widget.isTabActive) {
      _loadLiveVibes(forceRefresh: true);
    }
  }

  void _removeBlockedPreloads(String blockedUserId) {
    final blockedSources = _preloadedControllers.keys
        .where(
          (source) =>
              StorageMediaService.instance.ownerIdForReference(source) ==
              blockedUserId,
        )
        .toList();
    if (blockedSources.isEmpty) return;
    for (final source in blockedSources) {
      _preloadedControllers.remove(source)?.dispose();
      _preloadedReady.remove(source);
    }
    if (mounted) setState(() {});
  }

  Future<void> _refreshProtectedPreloads() async {
    if (_refreshingProtectedPreloads || _appInBackground) return;
    _refreshingProtectedPreloads = true;
    final service = StorageMediaService.instance;
    try {
      for (final entry in _preloadedControllers.entries.toList()) {
        if (!service.isProtectedReference(entry.key)) continue;
        final current = entry.value;
        try {
          final refreshed = await service.refreshVideoController(
            source: entry.key,
            current: current,
          );
          if (!mounted ||
              !identical(_preloadedControllers[entry.key], current)) {
            await refreshed.dispose();
            continue;
          }
          _preloadedControllers[entry.key] = refreshed;
          await current.dispose();
          if (!mounted) return;
          setState(() {});
        } catch (error) {
          debugPrint('Protected Vibe video access refresh failed: $error');
          if (identical(_preloadedControllers[entry.key], current)) {
            _preloadedControllers.remove(entry.key);
            _preloadedReady.remove(entry.key);
            await current.dispose();
            if (mounted) setState(() {});
          }
        }
      }
    } finally {
      _refreshingProtectedPreloads = false;
    }
  }

  @override
  void didUpdateWidget(covariant VibeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isTabActive && !oldWidget.isTabActive) {
      _pageEnteredAt = DateTime.now();
      if (_vibes.isEmpty || _userControlsNeedRefresh) {
        _loadLiveVibes(forceRefresh: _userControlsNeedRefresh);
      } else {
        _preloadAround(_currentIndex);
      }
    } else if (!widget.isTabActive &&
        oldWidget.isTabActive &&
        _currentIndex < _vibes.length) {
      _recordCurrentWatch();
    }
  }

  void _recordCurrentWatch() {
    if (_currentIndex < 0 || _currentIndex >= _vibes.length) return;
    final watchedSeconds = DateTime.now().difference(_pageEnteredAt).inSeconds;
    _recordEngagement(
      _vibes[_currentIndex],
      delta: watchedSeconds >= 4 ? 1.5 : (watchedSeconds < 2 ? -0.4 : 0.3),
      markSeen: true,
    );
    _pageEnteredAt = DateTime.now();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bg =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden;
    if (bg != _appInBackground && mounted) {
      setState(() => _appInBackground = bg);
    }
    if (state == AppLifecycleState.resumed && widget.isTabActive) {
      _pageEnteredAt = DateTime.now();
      final now = DateTime.now();
      if (_lastResumeRefreshAt == null ||
          now.difference(_lastResumeRefreshAt!) >=
              const Duration(seconds: 20)) {
        _lastResumeRefreshAt = now;
        _loadLiveVibes();
      }
    }
  }

  Future<void> _loadPersonalizationState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedMute = prefs.getBool(_prefMutedKey);
      if (savedMute != null && mounted) {
        _isMuted = savedMute;
      }
      final rawAffinity = prefs.getString(_scopedAffinityKey);
      if (rawAffinity != null && rawAffinity.isNotEmpty) {
        final decoded = jsonDecode(rawAffinity) as Map<String, dynamic>;
        _tagAffinity = decoded.map(
          (k, v) => MapEntry(k, (v as num).toDouble()),
        );
      }
      final seenList = prefs.getStringList(_scopedSeenKey) ?? const [];
      _seenIds
        ..clear()
        ..addAll(seenList);
      final savedIds = await DatabaseService.instance.fetchSavedPostIds();
      if (mounted) {
        setState(() {
          _savedReelIds
            ..clear()
            ..addAll(savedIds);
        });
      }
      _lastDisplayedVibeId = prefs.getString(_scopedLastShownKey);

      final complete =
          ProfileService.instance.cachedProfile ??
          await ProfileService.instance.loadCompleteProfile();
      final legacy = await DatabaseService.instance.fetchCurrentProfile();
      final interestTokens = <String>{};
      if (complete?.interestProfile != null) {
        for (final i in complete!.interestProfile!.interests) {
          final clean = i.trim().toLowerCase();
          if (clean.isNotEmpty) interestTokens.add(clean);
        }
      }
      if (legacy?['tags'] is List) {
        for (final t in (legacy!['tags'] as List)) {
          final clean = t.toString().trim().toLowerCase();
          if (clean.isNotEmpty) interestTokens.add(clean);
        }
      }
      _userInterests = interestTokens;
      _userCity =
          (complete?.userProfile?.city ??
                  legacy?['city']?.toString() ??
                  legacy?['location']?.toString() ??
                  '')
              .trim()
              .toLowerCase();
    } catch (error) {
      debugPrint('Could not load Vibe personalization: $error');
    }
  }

  Set<String> _extractKeywords(VibeItem item) {
    return VibeFeedRanker.extractKeywords([
      item.prompt,
      item.location,
      item.profession,
      ...item.interestTags,
      ...(item.authorProfile?.tags ?? const <String>[]),
    ]);
  }

  Future<void> _recordEngagement(
    VibeItem item, {
    double delta = 0,
    bool markSeen = false,
  }) async {
    if (markSeen) {
      _seenIds.add(item.id);
      // Keep seen cache bounded so videos can resurface later
      if (_seenIds.length > 80) {
        _seenIds.remove(_seenIds.first);
      }
    }
    if (delta != 0) {
      final tags = _extractKeywords(item);
      for (final tag in tags) {
        final next = ((_tagAffinity[tag] ?? 0) + delta).clamp(-5.0, 20.0);
        _tagAffinity[tag] = next;
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (delta != 0) {
        await prefs.setString(_scopedAffinityKey, jsonEncode(_tagAffinity));
      }
      if (markSeen) {
        await prefs.setStringList(_scopedSeenKey, _seenIds.toList());
      }
    } catch (error) {
      debugPrint('Could not save Vibe personalization: $error');
    }
  }

  List<VibeItem> _rankAndInterleaveVibes(List<VibeItem> candidates) {
    return VibeFeedRanker.rank(
      items: candidates,
      describe: (item) => VibeRankingItem(
        id: item.id,
        creatorId: item.creatorId,
        keywords: _extractKeywords(item),
        searchableText: [item.prompt, ...item.interestTags].join(' '),
        location: item.location,
        likes: item.likes,
        comments: item.comments,
        compatibility: item.compatibility,
      ),
      interests: _userInterests,
      tagAffinity: _tagAffinity,
      seenIds: _seenIds,
      userCity: _userCity,
      category: _selectedCategory,
      previousFirstId: _lastDisplayedVibeId,
      random: _rng,
    );
  }

  List<String> _parseInterestTags(dynamic raw) {
    if (raw is List) {
      return raw
          .map(
            (value) => value.toString().trim().replaceFirst(RegExp(r'^#'), ''),
          )
          .where((value) => value.isNotEmpty && value.toLowerCase() != 'barg')
          .toList();
    }
    if (raw is String) {
      return raw
          .split(RegExp(r'[,#]'))
          .map((value) => value.trim().replaceFirst(RegExp(r'^#'), ''))
          .where((value) => value.isNotEmpty && value.toLowerCase() != 'barg')
          .toList();
    }
    return const [];
  }

  Future<void> _saveLastShownVibe(String id) async {
    _lastDisplayedVibeId = id;
    try {
      final saved = await (await SharedPreferences.getInstance()).setString(
        _scopedLastShownKey,
        id,
      );
      if (!saved) debugPrint('Could not save the last Vibe video.');
    } catch (error) {
      debugPrint('Could not save the last Vibe video: $error');
    }
  }

  Future<void> _loadLiveVibes({bool forceRefresh = false}) async {
    final scoped = widget.initialUserVibes;
    if (scoped != null) {
      final startIdx = scoped.isEmpty
          ? 0
          : widget.initialIndex.clamp(0, scoped.length - 1);
      if (mounted) {
        setState(() {
          _allCandidates = List<VibeItem>.from(scoped);
          _vibes
            ..clear()
            ..addAll(scoped);
          _currentIndex = startIdx;
          _isLoading = false;
          _loadError = null;
        });
      }
      if (scoped.isNotEmpty) {
        _preloadAround(startIdx);
      }
      return;
    }

    final requestId = ++_feedLoadRequestId;
    final watchedSecondsBeforeRefresh =
        _currentIndex >= 0 && _currentIndex < _vibes.length
        ? DateTime.now().difference(_pageEnteredAt).inSeconds
        : 0;
    if (_vibes.isEmpty && mounted) {
      setState(() => _isLoading = true);
    }
    try {
      await _loadPersonalizationState();
      if (!mounted || requestId != _feedLoadRequestId) return;
      if (_vibes.isNotEmpty &&
          _currentIndex >= 0 &&
          _currentIndex < _vibes.length &&
          widget.isTabActive &&
          !_appInBackground) {
        final current = _vibes[_currentIndex];
        await _recordEngagement(
          current,
          delta: watchedSecondsBeforeRefresh >= 4
              ? 1.5
              : (watchedSecondsBeforeRefresh >= 2 ? 0.3 : 0),
          markSeen: true,
        );
        _lastDisplayedVibeId = current.id;
      }
      final locationPermissionGranted =
          LocationService.instance.isNearbyDiscoveryAvailable;
      final results = await Future.wait([
        DatabaseService.instance.fetchVyomReels(
          nearbyRadiusKm: locationPermissionGranted
              ? LocationService.nearbyRadiusKm
              : null,
        ),
        DatabaseService.instance.fetchAllBargPosts(forceRefresh: forceRefresh),
        DatabaseService.instance.fetchDiscoverProfiles(
          nearbyRadiusKm: locationPermissionGranted
              ? LocationService.nearbyRadiusKm
              : null,
        ),
        DatabaseService.instance.fetchBargProfiles(
          limit: 100,
          forceRefresh: forceRefresh,
        ),
        DatabaseService.instance.fetchLikedPostIds(),
        DatabaseService.instance.fetchBlockedAndMutedIds(),
      ]);
      final rows = results[0] as List<Map<String, dynamic>>;
      final bargPosts = results[1] as List<Map<String, dynamic>>;
      final realProfiles = results[2] as List<ProfileModel>;
      final bargProfiles = results[3] as List<Map<String, dynamic>>;
      final likedIds = results[4] as Set<String>;
      final hiddenUserIds = results[5] as Set<String>;
      if (!mounted || requestId != _feedLoadRequestId) return;
      _userControlsNeedRefresh = false;
      if (rows.isEmpty && bargPosts.isEmpty) {
        setState(() {
          _vibes.clear();
          _allCandidates = [];
          _currentIndex = 0;
          _isLoading = false;
        });
        return;
      }

      final rankedRealProfiles = await CompatibilityMatchService.instance
          .rankProfiles(realProfiles);
      final realById = {for (final p in rankedRealProfiles) p.id: p};
      final bargByUsername = <String, ProfileModel>{};
      for (final c in bargProfiles) {
        final uname = (c['barg_username']?.toString().trim() ?? '')
            .replaceFirst(RegExp(r'^@'), '')
            .toLowerCase();
        if (uname.isNotEmpty) {
          bargByUsername[uname] = DatabaseService.bargProfileToModel(c);
        }
      }

      final candidates = <VibeItem>[];
      final candidateIds = <String>{};
      final candidateMedia = <String>{};

      // 1. New signup / real user uploaded Vibe videos (vyom_reels)
      for (final r in rows) {
        final id = r['id']?.toString() ?? 'live_${candidates.length}';
        final videoUrl = r['video_url']?.toString();
        final thumbUrl = r['thumbnail_url']?.toString();
        if ((videoUrl == null || videoUrl.isEmpty) &&
            (thumbUrl == null || thumbUrl.isEmpty)) {
          continue;
        }
        final userId = r['user_id']?.toString().trim() ?? '';
        if (hiddenUserIds.contains(userId)) continue;
        final mediaKey = videoUrl?.isNotEmpty == true ? videoUrl! : thumbUrl!;
        if (!candidateIds.add(id) || !candidateMedia.add(mediaKey)) continue;
        final matchedReal = userId.isNotEmpty ? realById[userId] : null;
        final authorName =
            matchedReal?.name ??
            (r['author_name']?.toString() ?? 'VYOM Member');
        final age = matchedReal?.age ?? (r['age'] as int?) ?? 26;
        final profession =
            matchedReal?.profession ??
            (r['profession']?.toString() ?? 'VYOM Member');
        final location =
            matchedReal?.location ?? (r['location']?.toString() ?? 'India');
        final avatarUrl = matchedReal?.imageUrl.isNotEmpty == true
            ? matchedReal!.imageUrl
            : (r['avatar_url']?.toString() ?? '');
        final prompt =
            r['prompt']?.toString() ??
            r['caption']?.toString() ??
            'Vibe Moment';

        candidates.add(
          VibeItem(
            id: id,
            userName: authorName,
            age: age,
            creatorId: userId.isNotEmpty ? userId : id,
            profession: profession,
            location: location,
            compatibility: matchedReal?.hasPersonalizedMatch == true
                ? matchedReal!.compatibilityMatch.round()
                : 0,
            prompt: prompt,
            audioTrack: r['audio_track']?.toString() ?? 'Original Sound',
            avatarUrl: avatarUrl,
            thumbnailUrl: thumbUrl,
            videoUrl: videoUrl,
            interestTags: _parseInterestTags(
              r['interest_tags'] ?? r['tags'] ?? r['hashtags'] ?? r['category'],
            ),
            likes: (r['likes'] as int?) ?? (r['likes_count'] as int?) ?? 0,
            comments:
                (r['comments'] as int?) ?? (r['comments_count'] as int?) ?? 0,
            fallbackColor: const Color(0xFF2C1E26),
            authorProfile:
                matchedReal ??
                ProfileModel(
                  id: userId.isNotEmpty ? userId : id,
                  name: authorName,
                  age: age,
                  profession: profession,
                  location: location,
                  imageUrl: avatarUrl,
                  compatibilityMatch: 0,
                  distanceMiles: 2.0,
                  isVerified:
                      r['is_verified'] == true || r['is_official'] == true,
                  tags: const ['Vibe', 'Creator'],
                  whyYouMatch: prompt,
                  bio: prompt,
                  zodiac: 'Libra',
                  emotionalResonance: 0,
                ),
          ),
        );
      }

      // 2. Supabase BARG videos & media posts
      for (final b in bargPosts) {
        final bargId = b['barg_id']?.toString() ?? '${candidates.length}';
        final id = 'barg_$bargId';
        final media = DatabaseService.extractBargMedia(b);
        if (media.videoUrl == null && media.imageUrl == null) continue;
        final fullName = b['barg_owner_full_name']?.toString().trim() ?? '';
        final rawUsername =
            b['barg_owner_username']?.toString().trim() ?? 'Creator';
        final username = rawUsername.startsWith('@')
            ? rawUsername.substring(1)
            : rawUsername;
        final matchedBarg = bargByUsername[username.toLowerCase()];
        final ownerId = b['barg_owner_id']?.toString() ?? '';
        final linkedUserId =
            matchedBarg?.id ??
            (DatabaseService.instance.isFollowableUserId(ownerId)
                ? ownerId
                : '');
        if (linkedUserId.isNotEmpty && hiddenUserIds.contains(linkedUserId)) {
          continue;
        }
        final mediaKey = media.videoUrl ?? media.imageUrl!;
        if (!candidateIds.add(id) || !candidateMedia.add(mediaKey)) continue;
        final displayName =
            matchedBarg?.name ??
            (fullName.isNotEmpty ? fullName : '@$username');
        final caption = b['barg_caption']?.toString() ?? '';
        final avatar = matchedBarg?.imageUrl.isNotEmpty == true
            ? matchedBarg!.imageUrl
            : DatabaseService.bargProfileImageUrl(b);
        final loc = matchedBarg?.location.isNotEmpty == true
            ? matchedBarg!.location
            : (b['barg_location_name']?.toString().trim() ?? '');

        candidates.add(
          VibeItem(
            id: id,
            userName: displayName,
            age: matchedBarg?.age ?? 0,
            creatorId:
                b['barg_owner_id']?.toString() ??
                (username.isNotEmpty ? username : id),
            profession: '@$username',
            location: loc,
            compatibility: 0,
            prompt: caption.isNotEmpty ? caption : 'Featured Vibe',
            audioTrack: 'Original Sound — $displayName',
            avatarUrl: avatar,
            thumbnailUrl: media.imageUrl,
            videoUrl: media.videoUrl,
            interestTags: _parseInterestTags(
              b['barg_interest_tags'] ??
                  b['barg_tags'] ??
                  b['barg_hashtags'] ??
                  b['barg_category'],
            ),
            likes: (b['barg_likes_count'] as int?) ?? 0,
            comments: (b['barg_comments_count'] as int?) ?? 0,
            fallbackColor: const Color(0xFF2C1E26),
            authorProfile:
                matchedBarg ??
                ProfileModel(
                  id: 'barg_${b['barg_owner_id'] ?? username}',
                  name: displayName,
                  age: 0,
                  profession: '@$username',
                  location: loc,
                  imageUrl: avatar,
                  compatibilityMatch: 0,
                  distanceMiles: 0,
                  isVerified: false,
                  tags: const ['Vibe', 'Creator'],
                  whyYouMatch: 'VYOM community member.',
                  bio: caption.isNotEmpty ? caption : 'VYOM member profile.',
                  zodiac: '',
                  emotionalResonance: 0,
                ),
          ),
        );
      }

      if (candidates.isEmpty) {
        if (mounted && requestId == _feedLoadRequestId) {
          setState(() {
            _vibes.clear();
            _allCandidates = [];
            _currentIndex = 0;
            _isLoading = false;
          });
        }
        return;
      }

      for (final c in candidates) {
        if (likedIds.contains(c.id)) c.isLiked = true;
      }

      _allCandidates = candidates;
      final rankableCandidates = _videosOnly
          ? candidates
                .where((item) => item.videoUrl?.isNotEmpty == true)
                .toList()
          : candidates;
      final ranked = _rankAndInterleaveVibes(rankableCandidates);
      if (requestId != _feedLoadRequestId) return;
      _pageEnteredAt = DateTime.now();

      setState(() {
        _vibes
          ..clear()
          ..addAll(ranked);
        _currentIndex = 0;
        _isLoading = false;
        _loadError = null;
      });
      if (_pageController.hasClients) _pageController.jumpToPage(0);
      if (ranked.isNotEmpty) {
        await _saveLastShownVibe(ranked.first.id);
        await _recordEngagement(ranked.first, markSeen: true);
      }
      if (!mounted || requestId != _feedLoadRequestId) return;
      _preloadAround(0);
    } catch (e) {
      debugPrint('Vibe load failed (${e.runtimeType})');
      if (mounted && requestId == _feedLoadRequestId) {
        setState(() {
          _isLoading = false;
          _loadError = 'Could not load Vibes right now. Check your connection and try again.';
        });
      }
    }
  }

  void _applyFilterAndRank() {
    final pool = _videosOnly
        ? _allCandidates
              .where((v) => v.videoUrl != null && v.videoUrl!.isNotEmpty)
              .toList()
        : _allCandidates;
    final ranked = _rankAndInterleaveVibes(pool);
    setState(() {
      _vibes
        ..clear()
        ..addAll(ranked);
      _currentIndex = 0;
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
    if (ranked.isNotEmpty) {
      _saveLastShownVibe(ranked.first.id);
      _recordEngagement(ranked.first, markSeen: true);
    }
    _preloadAround(0);
  }

  void _preloadAround(int index) {
    if (!mounted || _vibes.isEmpty) return;
    final keepUrls = <String>{};
    for (int i = index - 1; i <= index + 2; i++) {
      if (i >= 0 && i < _vibes.length) {
        final u = _vibes[i].videoUrl;
        if (u != null && u.startsWith('http')) keepUrls.add(u);
      }
    }
    // Dispose far-away preloaded controllers to keep RAM bounded
    final staleKeys = _preloadedControllers.keys
        .where((k) => !keepUrls.contains(k))
        .toList();
    for (final k in staleKeys) {
      _preloadedControllers.remove(k)?.dispose();
      _preloadedReady.remove(k);
    }

    // Precache next 3 thumbnails using the shared CachedNetworkImage cache
    for (int i = index + 1; i <= index + 3; i++) {
      if (i < _vibes.length) {
        final thumb = _vibes[i].thumbnailUrl;
        if (thumb != null && thumb.startsWith('http')) {
          VyomNetworkImage.precacheUrls(context, [thumb], maxCount: 1);
        }
      }
    }

    // Pre-initialize the next 2 video controllers in the background
    for (int offset = 1; offset <= 2; offset++) {
      final nextIdx = index + offset;
      if (nextIdx >= _vibes.length) break;
      final nextUrl = _vibes[nextIdx].videoUrl;
      if (nextUrl != null &&
          nextUrl.startsWith('http') &&
          !_preloadedControllers.containsKey(nextUrl)) {
        unawaited(_preloadVideo(nextUrl));
      }
    }
  }

  Future<void> _preloadVideo(String source) async {
    VideoPlayerController? controller;
    try {
      final playbackUrl = await StorageMediaService.instance.resolvePlaybackUrl(
        source,
      );
      if (!mounted ||
          _preloadedControllers.containsKey(source) ||
          !_isInPreloadRange(source)) {
        return;
      }

      controller = VideoPlayerController.networkUrl(Uri.parse(playbackUrl));
      _preloadedControllers[source] = controller;
      await controller.initialize();
      if (!mounted || _preloadedControllers[source] != controller) {
        await controller.dispose();
        return;
      }
      await controller.setLooping(true);
      await controller.setVolume(_isMuted ? 0.0 : 1.0);
      await controller.pause();
      if (mounted) setState(() => _preloadedReady.add(source));
    } catch (_) {
      if (controller != null) {
        if (_preloadedControllers[source] == controller) {
          _preloadedControllers.remove(source);
        }
        _preloadedReady.remove(source);
        await controller.dispose();
      }
    }
  }

  bool _isInPreloadRange(String source) {
    for (var index = _currentIndex + 1; index <= _currentIndex + 2; index++) {
      if (index < _vibes.length && _vibes[index].videoUrl == source) {
        return true;
      }
    }
    return false;
  }

  void _openFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bgCol = ThemeController.cardColor(ctx);
        final textCol = ThemeController.textColor(ctx);
        final subCol = ThemeController.subtextColor(ctx);
        final accentCol = ThemeController.accentColor(ctx);
        return StatefulBuilder(
          builder: (ctx, setSheetState) => Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            decoration: BoxDecoration(
              color: bgCol,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ThemeController.borderColor(ctx),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(Icons.tune_rounded, color: accentCol, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Vibe Feed Filters',
                      style: AppTextStyles.headlineSm(color: textCol),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeTrackColor: accentCol,
                  title: Text(
                    'Videos Only',
                    style: AppTextStyles.titleSm(color: textCol),
                  ),
                  subtitle: Text(
                    'Show only reels with playable video',
                    style: AppTextStyles.bodySm(color: subCol),
                  ),
                  value: _videosOnly,
                  onChanged: (val) {
                    setSheetState(() => _videosOnly = val);
                    _applyFilterAndRank();
                  },
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _loadLiveVibes();
                    },
                    icon: Icon(Icons.refresh_rounded, color: accentCol),
                    label: Text(
                      'Refresh Vibe Feed',
                      style: TextStyle(color: accentCol),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: accentCol),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    DatabaseService.instance.userControlsChanges.removeListener(
      _onUserControlsChanged,
    );
    DatabaseService.instance.userControlsChanges.removeListener(
      _onUserControlsChanged,
    );
    _bargRefreshDebounce?.cancel();
    _bargProfilesChannel?.unsubscribe();
    _protectedVideoRefreshTimer?.cancel();
    _blockedUserSubscription?.cancel();
    _pageController.dispose();
    for (final ctrl in _preloadedControllers.values) {
      ctrl.dispose();
    }
    _preloadedControllers.clear();
    _preloadedReady.clear();
    super.dispose();
  }

  void _openAuthorProfile(VibeItem item) {
    Navigator.pushNamed(
      context,
      RouteNames.profileDetail,
      arguments:
          item.authorProfile ??
          ProfileModel(
            id: item.id,
            name: item.userName,
            age: item.age,
            profession: item.profession,
            location: item.location,
            imageUrl: item.avatarUrl,
            compatibilityMatch: 0,
            distanceMiles: 2.0,
            isVerified: false,
            tags: const ['Vibe', 'Creator'],
            whyYouMatch: item.prompt,
            bio: item.prompt,
            zodiac: 'Libra',
            emotionalResonance: 0,
          ),
    );
  }

  void _togglePlayPause() {
    setState(() {
      _isPlaying = !_isPlaying;
    });
  }

  Future<void> _toggleLike(int index) async {
    HapticFeedback.lightImpact();
    final item = _vibes[index];
    if (!_pendingLikeIds.add(item.id)) return;
    final wasLiked = item.isLiked;
    final previousLikes = item.likes;
    final nextLiked = !item.isLiked;
    setState(() {
      item.isLiked = nextLiked;
      item.likes = max(0, previousLikes + (nextLiked ? 1 : -1));
    });
    final isImportedPost = item.id.startsWith('barg_');
    final result = isImportedPost
        ? null
        : await DatabaseService.instance.toggleVibeReelLike(
            reelId: item.id,
            like: nextLiked,
          );
    final success = isImportedPost
        ? await DatabaseService.instance.toggleExplorePostLike(
            item.id,
            nextLiked,
          )
        : result != null && result.liked == nextLiked;
    if (!mounted) return;
    setState(() {
      _pendingLikeIds.remove(item.id);
      if (!success) {
        item.isLiked = wasLiked;
        item.likes = previousLikes;
      } else if (result != null) {
        item.likes = result.likesCount;
      }
    });
    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update like. Please retry.')),
      );
      return;
    }
    _recordEngagement(item, delta: nextLiked ? 3.0 : -1.5, markSeen: true);
  }

  Future<void> _toggleSave(int index) async {
    HapticFeedback.lightImpact();
    final item = _vibes[index];
    final nextSaved = !_savedReelIds.contains(item.id);
    setState(() {
      if (nextSaved) {
        _savedReelIds.add(item.id);
      } else {
        _savedReelIds.remove(item.id);
      }
    });
    final ok = await DatabaseService.instance.togglePostBookmark(
      item.id,
      nextSaved,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() {
        if (nextSaved) {
          _savedReelIds.remove(item.id);
        } else {
          _savedReelIds.add(item.id);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save reel. Please try again.')),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(nextSaved ? 'Reel saved!' : 'Removed from saved'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openCommentsSheet(BuildContext context, VibeItem item) {
    final TextEditingController commentCtrl = TextEditingController();
    final isImportedPost = item.id.startsWith('barg_');
    final commentsFuture = isImportedPost
        ? DatabaseService.instance.fetchExploreComments(item.id)
        : DatabaseService.instance.fetchVibeReelComments(item.id);
    var isSending = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bgCol = ThemeController.cardColor(ctx);
        final textCol = ThemeController.textColor(ctx);
        final subCol = ThemeController.subtextColor(ctx);
        final borderCol = ThemeController.borderColor(ctx);
        final surfaceLow = ThemeController.surfaceLow(ctx);
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.65,
          decoration: BoxDecoration(
            color: bgCol,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            left: AppDimensions.gutter,
            right: AppDimensions.gutter,
            top: 16,
          ),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: borderCol,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Responses & Vibes (${formatCompactCount(item.comments)})',
                    style: AppTextStyles.headlineSm(color: textCol)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, size: 20, color: subCol),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              Divider(color: borderCol, height: 16),
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: commentsFuture,
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final liveComments = snap.data ?? [];
                    if (liveComments.isEmpty) {
                      return Center(
                        child: Text(
                          'No comments yet. Be the first to respond!',
                          style: AppTextStyles.bodySm(color: subCol),
                        ),
                      );
                    }
                    return ListView.builder(
                      itemCount: liveComments.length,
                      itemBuilder: (_, i) {
                        final c = liveComments[i];
                        final name =
                            c['author_name']?.toString().trim().isNotEmpty ==
                                true
                            ? c['author_name'].toString().trim()
                            : 'VYOM Member';
                        final text = c['content']?.toString() ?? '';
                        return _buildCommentTile(ctx, name, text, 'Recent');
                      },
                    );
                  },
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: commentCtrl,
                          style: AppTextStyles.bodyMd(color: textCol),
                          decoration: InputDecoration(
                            hintText: 'Send a romantic vibe response...',
                            hintStyle: AppTextStyles.bodySm(color: subCol),
                            filled: true,
                            fillColor: surfaceLow,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(color: borderCol),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(color: borderCol),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        decoration: const BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: const Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          onPressed: () async {
                            if (isSending) return;
                            final text = commentCtrl.text.trim();
                            if (text.isEmpty) return;
                            isSending = true;
                            try {
                              final saved = isImportedPost
                                  ? await DatabaseService.instance
                                        .addExploreComment(item.id, text)
                                  : await DatabaseService.instance
                                        .addVibeReelComment(item.id, text);
                              if (!saved) {
                                if (!ctx.mounted) return;
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Could not post your response. Please retry.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              commentCtrl.clear();
                              if (mounted) {
                                setState(() => item.comments += 1);
                              }
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Vibe response delivered! 💫'),
                                  backgroundColor: AppColors.primary,
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            } finally {
                              isSending = false;
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ).whenComplete(commentCtrl.dispose);
  }

  Widget _buildCommentTile(
    BuildContext context,
    String name,
    String comment,
    String time,
  ) {
    final cleanName = name.trim();
    final initial = cleanName.isNotEmpty ? cleanName[0].toUpperCase() : 'V';
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: accentCol.withValues(alpha: 0.14),
            child: Text(
              initial,
              style: TextStyle(color: accentCol, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      cleanName.isNotEmpty ? cleanName : 'VYOM Member',
                      style: AppTextStyles.labelMd(color: textCol),
                    ),
                    Text(time, style: AppTextStyles.caption(color: subCol)),
                  ],
                ),
                const SizedBox(height: 2),
                Text(comment, style: AppTextStyles.bodySm(color: subCol)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      floatingActionButton: FloatingActionButton(
        heroTag: 'vibe_upload_fab',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        tooltip: 'Upload Vibe Video',
        onPressed: () async {
          final uploaded = await Navigator.pushNamed(
            context,
            RouteNames.videoUpload,
          );
          if (uploaded == true && mounted) {
            _loadLiveVibes();
          }
        },
        child: const Icon(Icons.videocam_rounded, size: 26),
      ),
      appBar: widget.initialUserVibes != null
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              foregroundColor: Colors.white,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                onPressed: () => Navigator.maybePop(context),
              ),
              title: Text(
                widget.scopedUserName != null &&
                        widget.scopedUserName!.trim().isNotEmpty
                    ? '${widget.scopedUserName!.trim()} • Vibes'
                    : 'Vibes',
                style: AppTextStyles.titleSm(color: Colors.white),
              ),
            )
          : CustomAppBar(
              title: '',
              isTransparent: true,
              onFilterTap: () => _openFilterSheet(context),
              showAvatar: false,
              trailingTitleContent: _buildCategoryTabs(),
            ),
      body: Stack(
        children: [
          if (_isLoading && _vibes.isEmpty)
            const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          else if (_vibes.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _loadError != null
                          ? Icons.cloud_off_outlined
                          : Icons.videocam_off_rounded,
                      size: 56,
                      color: Colors.white54,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _loadError != null
                          ? 'Could not load Vibes'
                          : (_videosOnly
                                ? 'No video Vibes found'
                                : 'No Vibes yet'),
                      style: AppTextStyles.headlineSm(color: Colors.white),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _loadError ??
                          (_videosOnly
                              ? 'Turn off Videos Only or refresh to see more sparks.'
                              : 'Be the first to upload a Vibe or refresh the feed.'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySm(color: Colors.white70),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _loadLiveVibes,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(
                        _loadError != null ? 'Retry' : 'Refresh Feed',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            // Swipeable Vertical Video PageView
            PageView.builder(
              controller: _pageController,
              scrollDirection: Axis.vertical,
              itemCount: _vibes.length,
              onPageChanged: (index) {
                if (_currentIndex >= 0 && _currentIndex < _vibes.length) {
                  final prevItem = _vibes[_currentIndex];
                  final watchedSeconds = DateTime.now()
                      .difference(_pageEnteredAt)
                      .inSeconds;
                  _recordEngagement(
                    prevItem,
                    delta: watchedSeconds >= 4
                        ? 1.5
                        : (watchedSeconds < 2 ? -0.4 : 0.3),
                    markSeen: true,
                  );
                }
                _pageEnteredAt = DateTime.now();
                _saveLastShownVibe(_vibes[index].id);
                _recordEngagement(_vibes[index], markSeen: true);
                setState(() {
                  _currentIndex = index;
                  _isPlaying = true;
                });
                _preloadAround(index);
              },
              itemBuilder: (context, index) {
                final item = _vibes[index];
                return _buildVibePage(item, index);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildCategoryTabs() {
    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: _categories.map((category) {
              final isSelected = category == _selectedCategory;
              final label = category == 'Nearby' ? 'Near Me' : category;
              return Semantics(
                button: true,
                selected: isSelected,
                label: label,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (isSelected) return;
                    HapticFeedback.selectionClick();
                    setState(() => _selectedCategory = category);
                    if (_allCandidates.isNotEmpty) {
                      _applyFilterAndRank();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      style:
                          AppTextStyles.labelSm(
                            color: isSelected ? Colors.white : Colors.white70,
                          ).copyWith(
                            fontSize: 11.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildVibePage(VibeItem item, int index) {
    return GestureDetector(
      onTap: _togglePlayPause,
      onDoubleTap: () {
        if (!_vibes[index].isLiked) {
          _toggleLike(index);
        }
        setState(() => _showHeartBurst = true);
        Future.delayed(const Duration(milliseconds: 650), () {
          if (mounted) setState(() => _showHeartBurst = false);
        });
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Background Media Surface
          Container(
            color: item.fallbackColor,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if ((item.videoUrl != null && item.videoUrl!.isNotEmpty) ||
                    (item.thumbnailUrl != null &&
                        item.thumbnailUrl!.isNotEmpty))
                  _VibeVideoBackground(
                    videoUrl: item.videoUrl,
                    thumbnailUrl: item.thumbnailUrl,
                    preloadedController: item.videoUrl != null
                        ? _preloadedControllers[item.videoUrl!]
                        : null,
                    preloadedReady:
                        item.videoUrl != null &&
                        _preloadedReady.contains(item.videoUrl!),
                    isActive: index == _currentIndex,
                    isPlaying:
                        widget.isTabActive &&
                        _isPlaying &&
                        !_appInBackground &&
                        (ModalRoute.of(context)?.isCurrent ?? true) &&
                        index == _currentIndex,
                    isMuted: _isMuted,
                  )
                else
                  Image.asset(
                    item.avatarUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [item.fallbackColor, const Color(0xFF151316)],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                // Gradient Scrim for text legibility
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black45,
                        Colors.transparent,
                        Colors.black87,
                      ],
                      stops: [0.0, 0.45, 1.0],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Double-tap heart burst indicator
          if (_showHeartBurst)
            Center(
              child: Icon(
                Icons.favorite_rounded,
                size: 88,
                color: AppColors.primary.withValues(alpha: 0.9),
              ),
            ),

          // Play / Pause central indicator (when paused)
          if (!_isPlaying)
            Center(
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  size: 48,
                  color: Colors.white,
                ),
              ),
            ),

          // Right Interaction Action Rail
          Positioned(
            right: 16,
            bottom: 88,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Profile Avatar with follow badge
                GestureDetector(
                  onTap: () => _openAuthorProfile(item),
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.primary,
                            width: 2,
                          ),
                        ),
                        child: ClipOval(
                          child: VyomNetworkImage(
                            imageUrl: item.avatarUrl,
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            memCacheWidth: 160,
                          ),
                        ),
                      ),
                      Transform.translate(
                        offset: const Offset(0, 6),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.add,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // Like Button
                _buildActionRailButton(
                  icon: item.isLiked ? Icons.favorite : Icons.favorite_border,
                  iconColor: item.isLiked ? AppColors.primary : Colors.white,
                  label: formatCompactCount(item.likes),
                  onTap: () => _toggleLike(index),
                ),
                const SizedBox(height: 18),

                // Comment Button
                _buildActionRailButton(
                  icon: Icons.chat_bubble_outline_rounded,
                  iconColor: Colors.white,
                  label: formatCompactCount(item.comments),
                  onTap: () => _openCommentsSheet(context, item),
                ),
                const SizedBox(height: 18),

                // Save / Bookmark Button
                _buildActionRailButton(
                  icon: _savedReelIds.contains(item.id)
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  iconColor: _savedReelIds.contains(item.id)
                      ? AppColors.primary
                      : Colors.white,
                  label: _savedReelIds.contains(item.id) ? 'Saved' : 'Save',
                  onTap: () => _toggleSave(index),
                ),
                const SizedBox(height: 18),

                // Mute / Unmute Button
                _buildActionRailButton(
                  icon: _isMuted
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  iconColor: Colors.white,
                  label: _isMuted ? 'Muted' : 'Sound',
                  onTap: () async {
                    HapticFeedback.selectionClick();
                    final next = !_isMuted;
                    setState(() => _isMuted = next);
                    try {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool(_prefMutedKey, next);
                    } catch (_) {}
                  },
                ),
                const SizedBox(height: 18),

                // Personalized compatibility appears only when scored.
                if (item.authorProfile?.hasPersonalizedMatch == true) ...[
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: AppColors.roseVelvetGradient,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.4),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          size: 16,
                          color: Colors.white,
                        ),
                        Text(
                          '${item.compatibility}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],

                // Share / Spark Button
                _buildActionRailButton(
                  icon: Icons.share_rounded,
                  iconColor: Colors.white,
                  label: 'Share',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Clipboard.setData(
                      ClipboardData(
                        text:
                            '${item.userName} (${item.location}): "${item.prompt}"\nhttps://www.vyomsocial.com/vibe/${item.id}',
                      ),
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Vibe link copied for ${item.userName} ✨',
                        ),
                        backgroundColor: AppColors.primary,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // Bottom Metadata & Prompt Section
          Positioned(
            left: 16,
            right: 80,
            bottom: 8,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // User Name and Age Pill (Tap to open exact author profile)
                GestureDetector(
                  onTap: () => _openAuthorProfile(item),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              item.age > 0
                                  ? '${item.userName}, ${item.age}'
                                  : item.userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  AppTextStyles.headlineSm(color: Colors.white)
                                      .copyWith(
                                        fontWeight: FontWeight.w700,
                                        shadows: [
                                          const Shadow(
                                            color: Colors.black87,
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                            ),
                          ),
                          if (item.authorProfile?.isVerified == true ||
                              item.authorProfile?.hasGoldBadge == true) ...[
                            const SizedBox(width: 6),
                            VyomVerificationBadge(
                              isVerified:
                                  item.authorProfile?.isVerified == true,
                              isOfficial:
                                  item.authorProfile?.isOfficial == true,
                              isPremium: item.authorProfile?.isPremium == true,
                              size: 16,
                              standardColor: Colors.white,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Profession & Location
                      Text(
                        '${item.profession} • ${item.location}',
                        style:
                            AppTextStyles.bodySm(
                              color: Colors.white.withValues(alpha: 0.85),
                            ).copyWith(
                              shadows: [
                                const Shadow(
                                  color: Colors.black87,
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Video Caption (Transparent background)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final captionStyle =
                        AppTextStyles.bodyMd(color: Colors.white).copyWith(
                          fontWeight: FontWeight.w500,
                          shadows: const [
                            Shadow(color: Colors.black87, blurRadius: 6),
                          ],
                        );
                    final captionLayout = TextPainter(
                      text: TextSpan(text: item.prompt, style: captionStyle),
                      maxLines: 2,
                      textDirection: Directionality.of(context),
                    )..layout(maxWidth: constraints.maxWidth);
                    final isExpanded = _expandedCaptionIds.contains(item.id);
                    final hasMore =
                        captionLayout.didExceedMaxLines ||
                        item.prompt.trim().length > 75;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item.prompt,
                            style: captionStyle,
                            maxLines: isExpanded ? 8 : 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (hasMore)
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  if (isExpanded) {
                                    _expandedCaptionIds.remove(item.id);
                                  } else {
                                    _expandedCaptionIds.add(item.id);
                                  }
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  isExpanded ? 'View less' : 'View more',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),

                // Soundtrack Audio Wave Bar
                Row(
                  children: [
                    const Icon(
                      Icons.music_note_rounded,
                      size: 16,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.audioTrack,
                        style: AppTextStyles.caption(color: Colors.white70),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionRailButton({
    required IconData icon,
    required Color iconColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 26),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Real network video player for Vibe reels & BARG videos, with thumbnail fallback.
class _VibeVideoBackground extends StatefulWidget {
  final String? videoUrl;
  final String? thumbnailUrl;
  final VideoPlayerController? preloadedController;
  final bool preloadedReady;
  final bool isActive;
  final bool isPlaying;
  final bool isMuted;

  const _VibeVideoBackground({
    this.videoUrl,
    this.thumbnailUrl,
    this.preloadedController,
    this.preloadedReady = false,
    required this.isActive,
    required this.isPlaying,
    this.isMuted = false,
  });

  @override
  State<_VibeVideoBackground> createState() => _VibeVideoBackgroundState();
}

class _VibeVideoBackgroundState extends State<_VibeVideoBackground> {
  VideoPlayerController? _ownedController;
  bool _ownedInitialized = false;
  bool _accessRevoked = false;
  bool _refreshingVideo = false;
  Timer? _accessRefreshTimer;
  StreamSubscription<String>? _blockedUserSubscription;

  VideoPlayerController? get _activeController =>
      widget.preloadedController ?? _ownedController;

  bool get _isReady => widget.preloadedController != null
      ? (widget.preloadedReady &&
            widget.preloadedController!.value.isInitialized)
      : _ownedInitialized;

  @override
  void initState() {
    super.initState();
    _watchForBlock(widget.videoUrl);
    if (widget.preloadedController == null &&
        widget.isActive &&
        widget.isPlaying) {
      _initPlayerIfNeeded();
    } else if (widget.preloadedController != null) {
      _syncPlayback();
    }
  }

  Future<void> _initPlayerIfNeeded() async {
    if (_accessRevoked ||
        widget.preloadedController != null ||
        _ownedController != null) {
      return;
    }
    final url = widget.videoUrl;
    if (url == null || !url.startsWith('http')) return;
    try {
      final playbackUrl = await StorageMediaService.instance.resolvePlaybackUrl(
        url,
      );
      if (!mounted) return;
      final ctrl = VideoPlayerController.networkUrl(Uri.parse(playbackUrl));
      _ownedController = ctrl;
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.setVolume(widget.isMuted ? 0.0 : 1.0);
      if (!mounted) return;
      setState(() => _ownedInitialized = true);
      _startAccessRefresh();
      _syncPlayback();
    } catch (e) {
      debugPrint('Vibe video init notice: $e');
    }
  }

  void _syncPlayback() {
    if (_accessRevoked) return;
    final ctrl = _activeController;
    if (ctrl == null || !_isReady) return;
    ctrl.setVolume(widget.isMuted ? 0.0 : 1.0);
    if (widget.isActive && widget.isPlaying) {
      if (!ctrl.value.isPlaying) ctrl.play();
    } else {
      if (ctrl.value.isPlaying) ctrl.pause();
    }
  }

  @override
  void didUpdateWidget(covariant _VibeVideoBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _accessRefreshTimer?.cancel();
      _blockedUserSubscription?.cancel();
      _accessRevoked = false;
      _watchForBlock(widget.videoUrl);
      _ownedController?.dispose();
      _ownedController = null;
      _ownedInitialized = false;
    }
    if (widget.preloadedController == null && _ownedController == null) {
      if (widget.isActive && widget.isPlaying) {
        _initPlayerIfNeeded();
      }
      return;
    }
    if (_isReady) {
      _syncPlayback();
    }
  }

  void _watchForBlock(String? source) {
    final ownerId = source == null
        ? null
        : StorageMediaService.instance.ownerIdForReference(source);
    if (ownerId == null) return;
    _blockedUserSubscription = StorageMediaService.instance.blockedUsers.listen(
      (blockedUserId) {
        if (blockedUserId == ownerId) _stopProtectedVideo();
      },
    );
  }

  void _startAccessRefresh() {
    final source = widget.videoUrl;
    if (source == null ||
        !StorageMediaService.instance.isProtectedReference(source)) {
      return;
    }
    _accessRefreshTimer?.cancel();
    _accessRefreshTimer = Timer.periodic(
      StorageMediaService.playbackRefreshInterval,
      (_) => _refreshOwnedVideo(),
    );
  }

  Future<void> _refreshOwnedVideo() async {
    final source = widget.videoUrl;
    final current = _ownedController;
    if (_refreshingVideo ||
        source == null ||
        current == null ||
        _accessRevoked) {
      return;
    }
    _refreshingVideo = true;
    try {
      final refreshed = await StorageMediaService.instance
          .refreshVideoController(source: source, current: current);
      if (!mounted ||
          source != widget.videoUrl ||
          current != _ownedController ||
          _accessRevoked) {
        await refreshed.dispose();
        return;
      }
      setState(() {
        _ownedController = refreshed;
        _ownedInitialized = true;
      });
      await current.dispose();
    } catch (error) {
      debugPrint('Protected Vibe video access refresh failed: $error');
      await _stopProtectedVideo();
    } finally {
      _refreshingVideo = false;
    }
  }

  Future<void> _stopProtectedVideo() async {
    _accessRevoked = true;
    _accessRefreshTimer?.cancel();
    final active = _activeController;
    final owned = _ownedController;
    _ownedController = null;
    _ownedInitialized = false;
    if (mounted) setState(() {});
    if (owned != null) {
      await owned.pause();
      await owned.dispose();
    } else if (active != null && widget.preloadedController == null) {
      await active.pause();
    }
  }

  @override
  void dispose() {
    _accessRefreshTimer?.cancel();
    _blockedUserSubscription?.cancel();
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _activeController;
    if (_isReady && ctrl != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: ctrl.value.size.width,
              height: ctrl.value.size.height,
              child: VideoPlayer(ctrl),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: VideoProgressIndicator(
              ctrl,
              allowScrubbing: false,
              padding: EdgeInsets.zero,
              colors: VideoProgressColors(
                playedColor: AppColors.primary,
                bufferedColor: Colors.white24,
                backgroundColor: Colors.white12,
              ),
            ),
          ),
        ],
      );
    }

    if (widget.thumbnailUrl != null && widget.thumbnailUrl!.isNotEmpty) {
      return Stack(
        fit: StackFit.expand,
        children: [
          VyomNetworkImage(
            imageUrl: widget.thumbnailUrl!,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),
          if (widget.isActive && (widget.videoUrl?.startsWith('http') ?? false))
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LinearProgressIndicator(
                minHeight: 2,
                color: AppColors.primary,
                backgroundColor: Colors.white12,
              ),
            ),
        ],
      );
    }

    return const Center(
      child: Icon(Icons.music_video_rounded, size: 80, color: Colors.white24),
    );
  }
}
