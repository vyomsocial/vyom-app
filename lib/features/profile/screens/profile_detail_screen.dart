import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/count_formatter.dart';
import '../../../core/utils/post_timestamp_formatter.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/chat_model.dart';
import '../../../models/complete_user_profile_model.dart';
import '../../../models/profile_media_item.dart';
import '../../../models/profile_model.dart';
import '../widgets/follow_list_sheet.dart';
import '../widgets/vyom_username_pill.dart';
import '../../swipe/models/swipe_profile.dart';
import '../../swipe/screens/swipe_match_celebration_screen.dart';
import '../../vibe/screens/vibe_screen.dart';
import 'profile_media_detail_screen.dart';

typedef FollowStatusLoader = Future<bool?> Function(String targetId);
typedef ProfileAccessStatusLoader = Future<ProfileAccessStatus?> Function(
  String targetId,
);
typedef CompleteProfileLoader = Future<CompleteUserProfile?> Function(
  String targetId,
);

/// Full Profile & Compatibility Screen
/// Displays Supabase member profiles and legacy imported profiles with media,
/// compatibility synthesis, like/swipe persistence, and realtime chat launch.
class ProfileDetailScreen extends StatefulWidget {
  final ProfileModel? profile;
  final FollowStatusLoader? loadFollowStatus;
  final ProfileAccessStatusLoader? loadProfileAccessStatus;
  final CompleteProfileLoader? loadCompleteProfile;
  final bool isPublicPreview;

  const ProfileDetailScreen({
    super.key,
    this.profile,
    this.loadFollowStatus,
    this.loadProfileAccessStatus,
    this.loadCompleteProfile,
    this.isPublicPreview = false,
  });

  @override
  State<ProfileDetailScreen> createState() => _ProfileDetailScreenState();
}

class _ProfileDetailScreenState extends State<ProfileDetailScreen> {
  bool _isLiked = false;
  bool _canUseDating = false;
  bool _isFollowing = false;
  bool _isConnected = false;
  bool _isPrivateLocked = false;
  bool _connectionStatusLoading = true;
  bool _connectionStatusUnavailable = false;
  bool _connectionActionInProgress = false;
  bool _followStatusLoading = true;
  bool _followStatusUnavailable = false;
  String _connectRequestStatus = 'none';
  String _connectRequestDirection = 'none';
  int _followersCount = 0;
  int _followingCount = 0;
  int? _bargFollowersFloor;
  int? _bargFollowingFloor;
  bool _followersUnavailable = false;
  bool _followingUnavailable = false;
  bool _loadingMedia = true;
  bool _completeProfileLoaded = false;
  String? _mediaLoadError;
  int _selectedTab = 0; // 0: Posts, 1: Vibes, 2: Photos
  int _activePhotoIndex = 0;
  List<String> _galleryPhotos = [];
  List<Map<String, String>> _posts = [];
  List<Map<String, String>> _vibes = [];
  List<Map<String, dynamic>> _highlights = [];
  CompleteUserProfile? _completeProfile;
  final Set<String> _likedPostIds = {};
  final Set<String> _savedPostIds = {};
  final Set<String> _pendingLikePostIds = {};

  static const ProfileModel _fallbackProfile = ProfileModel(
    id: '',
    name: 'VYOM Member',
    age: 25,
    profession: 'Creator',
    location: 'India',
    imageUrl: '',
    compatibilityMatch: 0,
    hasPersonalizedMatch: false,
    distanceMiles: 2.0,
    isVerified: false,
    tags: ['VYOM'],
    whyYouMatch: 'Explore live profiles on VYOM Discover.',
    bio: 'VYOM Member',
    zodiac: 'Libra',
    emotionalResonance: 90.0,
  );

  ProfileModel get effectiveProfile => widget.profile ?? _fallbackProfile;

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.followStatsChanges.addListener(
      _refreshFollowStats,
    );
    DatabaseService.instance.connectStateChanges.addListener(
      _refreshConnectionStatus,
    );
    final initialImg = effectiveProfile.imageUrl.trim();
    if (initialImg.isNotEmpty) {
      _galleryPhotos = [initialImg];
    }
    _loadUserContent();
    _loadDatingEligibility();
  }

  Future<void> _loadDatingEligibility() async {
    final canUseDating = await DatabaseService.instance.isAdultAccount();
    if (mounted) setState(() => _canUseDating = canUseDating);
  }

  @override
  void dispose() {
    DatabaseService.instance.followStatsChanges.removeListener(
      _refreshFollowStats,
    );
    DatabaseService.instance.connectStateChanges.removeListener(
      _refreshConnectionStatus,
    );
    super.dispose();
  }

  Future<void> _refreshFollowStats() async {
    final profile = effectiveProfile;
    if (profile.id.isEmpty || profile.id.startsWith('barg_')) {
      return;
    }
    final followStatus = await _fetchFollowStatus(profile.id);
    final accessStatus = await _fetchProfileAccessStatus(profile.id);
    var shouldReloadPrivateContent = false;
    if (mounted) {
      setState(() {
        if (followStatus != null) _isFollowing = followStatus;
        _followStatusUnavailable = followStatus == null;
        _followStatusLoading = false;
        if (accessStatus != null) {
          final wasPrivateLocked = _isPrivateLocked;
          _isConnected = accessStatus.isConnected;
          _isPrivateLocked =
              accessStatus.isPrivate && !accessStatus.isConnected;
          _connectRequestStatus = accessStatus.requestStatus;
          _connectRequestDirection = accessStatus.requestDirection;
          _connectionStatusUnavailable = false;
          shouldReloadPrivateContent = wasPrivateLocked != _isPrivateLocked;
        }
      });
    }
    try {
      final stats = await DatabaseService.instance.fetchFollowStats(profile.id);
      if (!mounted) return;
      setState(() {
        _followersCount = math.max(stats.followers, _bargFollowersFloor ?? 0);
        _followingCount = math.max(stats.following, _bargFollowingFloor ?? 0);
        _followersUnavailable = false;
        _followingUnavailable = false;
      });
    } catch (error) {
      debugPrint('Could not refresh profile follow counts: $error');
      if (!mounted) return;
      if (_bargFollowersFloor != null || _bargFollowingFloor != null) return;
      setState(() {
        _followersUnavailable = true;
        _followingUnavailable = true;
      });
    }
    if (shouldReloadPrivateContent) await _loadUserContent();
  }

  Future<void> _refreshConnectionStatus() async {
    final profile = effectiveProfile;
    if (!DatabaseService.instance.isFollowableUserId(profile.id)) return;
    final status = await _fetchProfileAccessStatus(profile.id);
    if (!mounted || status == null) return;

    var shouldReloadContent = false;
    setState(() {
      final wasPrivateLocked = _isPrivateLocked;
      _isConnected = status.isConnected;
      _isPrivateLocked = status.isPrivate && !status.isConnected;
      _connectRequestStatus = status.requestStatus;
      _connectRequestDirection = status.requestDirection;
      _connectionStatusUnavailable = false;
      shouldReloadContent = wasPrivateLocked != _isPrivateLocked;
    });
    if (shouldReloadContent) await _loadUserContent();
  }

  Future<void> _loadCompleteProfile(String userId) async {
    try {
      final loader = widget.loadCompleteProfile;
      final profile = loader == null
          ? await ProfileService.instance.fetchUserCompleteProfile(userId)
          : await loader(userId);
      if (!mounted) return;
      setState(() {
        _completeProfile = profile;
        _completeProfileLoaded = true;
      });
    } catch (error) {
      debugPrint('Could not load visible profile details: $error');
      if (!mounted) return;
      setState(() {
        _completeProfile = null;
        _completeProfileLoaded = true;
      });
    }
  }

  bool get _canDisplayProfilePhotos {
    final profile = effectiveProfile;
    if (profile.id.startsWith('barg_') ||
        profile.id == DatabaseService.instance.currentUserId) {
      return true;
    }
    return _completeProfileLoaded &&
        _completeProfile?.visibility?.canViewPhotos == true;
  }

  String _formatCompactCount(int count) => formatCompactCount(count);

  Future<bool?> _fetchFollowStatus(String targetId) {
    final loader = widget.loadFollowStatus;
    if (loader != null) return loader(targetId);
    return DatabaseService.instance.fetchFollowStatus(
      targetId,
      forceRefresh: true,
    );
  }

  Future<ProfileAccessStatus?> _fetchProfileAccessStatus(String targetId) {
    final loader = widget.loadProfileAccessStatus;
    if (loader != null) return loader(targetId);
    return DatabaseService.instance.fetchProfileAccessStatus(targetId);
  }

  Future<void> _loadUserContent() async {
    if (mounted) {
      setState(() {
        _loadingMedia = true;
        _mediaLoadError = null;
        _completeProfile = null;
        _completeProfileLoaded = false;
        _connectionStatusLoading = true;
        _connectionStatusUnavailable = false;
        _followStatusLoading = true;
        _followStatusUnavailable = false;
      });
    }
    try {
      final p = effectiveProfile;
      final isBarg = p.id.startsWith('barg_');
      final handleUsername =
          p.username?.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase() ??
          '';
      final profUsername = p.profession.startsWith('@')
          ? p.profession.substring(1).trim().toLowerCase()
          : '';
      final username = handleUsername.isNotEmpty
          ? handleUsername
          : profUsername;

      final loadedPosts = <Map<String, String>>[];
      final loadedVibes = <Map<String, String>>[];
      var loadedHighlights = <Map<String, dynamic>>[];

      final coreResults = await Future.wait([
        isBarg ? Future<bool?>.value(false) : _fetchFollowStatus(p.id),
        (!isBarg && p.id.isNotEmpty)
            ? _fetchProfileAccessStatus(p.id)
            : Future<ProfileAccessStatus?>.value(null),
        DatabaseService.instance
            .fetchFollowStats(p.id)
            .then<({int followers, int following})?>((v) => v)
            .catchError((error) {
              debugPrint('Could not load profile follow counts: $error');
              return null;
            }),
      ]);

      final followStatus = coreResults[0] as bool?;
      final accessStatus = coreResults[1] as ProfileAccessStatus?;
      final followStats = coreResults[2] as ({int followers, int following})?;
      final privateLocked =
          !isBarg &&
          (accessStatus == null ||
              (accessStatus.isPrivate && !accessStatus.isConnected));
      if (!isBarg && p.id.isNotEmpty && !privateLocked) {
        await _loadCompleteProfile(p.id);
      }
      final canViewProfilePhotos =
          isBarg ||
          p.id == DatabaseService.instance.currentUserId ||
          _completeProfile?.visibility?.canViewPhotos == true;
      List<String> galleryUrls = const [];
      if (!isBarg &&
          p.id.isNotEmpty &&
          !privateLocked &&
          canViewProfilePhotos) {
        galleryUrls = await DatabaseService.instance.fetchProfileGalleryUrls(
          p.id,
        );
      }
      final mergedGallery = <String>[
        if (canViewProfilePhotos && p.imageUrl.trim().isNotEmpty)
          p.imageUrl.trim(),
        if (canViewProfilePhotos)
          ...galleryUrls.where((u) => u.trim() != p.imageUrl.trim()),
      ];
      int? bargFollowers = p.followersCount;
      int? bargFollowing = p.followingCount;
      String? bargAvatarUrl;
      if ((isBarg || username.isNotEmpty) &&
          (bargFollowers == null ||
              bargFollowing == null ||
              p.imageUrl.trim().isEmpty)) {
        try {
          final bargProfiles = await DatabaseService.instance.fetchBargProfiles(
            limit: 100,
          );
          for (final row in bargProfiles) {
            final converted = DatabaseService.bargProfileToModel(row);
            final convertedUsername = (converted.username ?? '')
                .replaceFirst(RegExp(r'^@'), '')
                .toLowerCase();
            if (converted.id == p.id ||
                (username.isNotEmpty &&
                    (convertedUsername == username ||
                        converted.profession.toLowerCase() == '@$username'))) {
              bargFollowers ??= converted.followersCount;
              bargFollowing ??= converted.followingCount;
              if (converted.imageUrl.trim().isNotEmpty) {
                bargAvatarUrl = converted.imageUrl.trim();
              }
              break;
            }
          }
        } catch (error) {
          debugPrint('Could not load legacy profile follow counts: $error');
        }
      }
      if (canViewProfilePhotos &&
          mergedGallery.isEmpty &&
          bargAvatarUrl != null &&
          bargAvatarUrl.isNotEmpty) {
        mergedGallery.add(bargAvatarUrl);
      }
      final effectiveFollowers = (bargFollowers != null || followStats != null)
          ? math.max(followStats?.followers ?? 0, bargFollowers ?? 0)
          : null;
      final effectiveFollowing = (bargFollowing != null || followStats != null)
          ? math.max(followStats?.following ?? 0, bargFollowing ?? 0)
          : null;
      if (mounted) {
        setState(() {
          if (followStatus != null) _isFollowing = followStatus;
          _connectionStatusLoading = false;
          _connectionStatusUnavailable = !isBarg && accessStatus == null;
          _followStatusLoading = false;
          _followStatusUnavailable = followStatus == null;
          _isConnected = accessStatus?.isConnected ?? false;
          _isPrivateLocked = privateLocked;
          _connectRequestStatus = accessStatus?.requestStatus ?? 'unknown';
          _connectRequestDirection =
              accessStatus?.requestDirection ?? 'unknown';
          _bargFollowersFloor = bargFollowers;
          _bargFollowingFloor = bargFollowing;
          _followersCount = effectiveFollowers ?? 0;
          _followingCount = effectiveFollowing ?? 0;
          _followersUnavailable = effectiveFollowers == null;
          _followingUnavailable = effectiveFollowing == null;
          if (mergedGallery.isNotEmpty) {
            _galleryPhotos = mergedGallery;
            if (_activePhotoIndex >= _galleryPhotos.length) {
              _activePhotoIndex = 0;
            }
          }
        });
      }

      if (privateLocked) {
        if (mounted) {
          setState(() {
            _posts = const [];
            _vibes = const [];
            _loadingMedia = false;
            _completeProfile = null;
            _completeProfileLoaded = true;
          });
        }
        return;
      }

      if (isBarg) {
        if (mounted) setState(() => _completeProfileLoaded = true);
        final bargPosts = await DatabaseService.instance
            .fetchBargPostsForProfile(
              profileId: p.id,
              username: username,
              forceRefresh: true,
            );
        for (final bp in bargPosts) {
          final media = DatabaseService.extractBargMedia(bp);
          final item = <String, String>{
            'id': bp['barg_id']?.toString() ?? '',
            'image': media.imageUrl ?? '',
            'videoUrl': media.videoUrl ?? '',
            'title': bp['barg_caption']?.toString() ?? 'Post',
            'isVideo': media.videoUrl?.isNotEmpty == true ? '1' : '0',
          };
          loadedPosts.add(item);
          if (media.videoUrl?.isNotEmpty == true) loadedVibes.add(item);
        }
        if (p.id.isNotEmpty && !p.id.startsWith('barg_')) {
          try {
            final extra = await Future.wait([
              DatabaseService.instance.fetchCommunityPosts(),
              DatabaseService.instance.fetchVyomReels(),
            ]);
            for (final cp in extra[0]) {
              final author = (cp['user_id'] ?? cp['author_id'])?.toString();
              if (author == p.id) {
                final mediaUrl =
                    (cp['media_object_key'] ?? cp['media_url'])?.toString() ??
                    '';
                final explicitVideoUrl = cp['video_url']?.toString() ?? '';
                final videoUrl = explicitVideoUrl.isNotEmpty
                    ? explicitVideoUrl
                    : (_isVideoUrl(mediaUrl) ? mediaUrl : '');
                final postItem = <String, String>{
                  'id': cp['id']?.toString() ?? '',
                  'image': videoUrl.isNotEmpty
                      ? cp['thumbnail_url']?.toString() ?? ''
                      : mediaUrl,
                  'videoUrl': videoUrl,
                  'title': cp['content']?.toString().trim().isNotEmpty == true
                      ? cp['content'].toString().trim()
                      : (cp['title']?.toString() ?? 'Post'),
                  'isVideo': videoUrl.isNotEmpty ? '1' : '0',
                  'createdAt': cp['created_at']?.toString() ?? '',
                };
                loadedPosts.add(postItem);
                if (videoUrl.isNotEmpty) loadedVibes.add(postItem);
              }
            }
            for (final r in extra[1]) {
              final author = (r['user_id'] ?? r['author_id'])?.toString();
              if (author == p.id) {
                loadedVibes.add({
                  'id': r['id']?.toString() ?? '',
                  'image': r['thumbnail_url']?.toString() ?? '',
                  'videoUrl':
                      (r['object_key'] ?? r['video_url'])?.toString() ?? '',
                  'title':
                      r['caption']?.toString() ??
                      r['prompt']?.toString() ??
                      'Vibe',
                  'isVideo': '1',
                  'createdAt': r['created_at']?.toString() ?? '',
                });
              }
            }
          } catch (_) {}
        }
      } else {
        final results = await Future.wait([
          DatabaseService.instance.fetchUserCommunityPosts(p.id),
          DatabaseService.instance.fetchUserVyomReels(p.id),
          DatabaseService.instance.fetchProfileHighlights(p.id),
          if (username.isNotEmpty)
            DatabaseService.instance.fetchBargPostsForProfile(
              profileId: p.id,
              username: username,
            )
          else
            Future<List<Map<String, dynamic>>>.value(const []),
        ]);
        final seenPostIds = <String>{};
        final seenVibeIds = <String>{};
        for (final cp in results[0]) {
          final id = cp['id']?.toString() ?? '';
          final mediaUrl =
              (cp['media_object_key'] ?? cp['media_url'])?.toString() ?? '';
          final explicitVideoUrl = cp['video_url']?.toString() ?? '';
          final videoUrl = explicitVideoUrl.isNotEmpty
              ? explicitVideoUrl
              : (_isVideoUrl(mediaUrl) ? mediaUrl : '');
          final postItem = <String, String>{
            'id': id,
            'image': videoUrl.isNotEmpty
                ? cp['thumbnail_url']?.toString() ?? ''
                : mediaUrl,
            'videoUrl': videoUrl,
            'title': cp['content']?.toString().trim().isNotEmpty == true
                ? cp['content'].toString().trim()
                : (cp['title']?.toString() ?? 'Post'),
            'isVideo': videoUrl.isNotEmpty ? '1' : '0',
            'createdAt': cp['created_at']?.toString() ?? '',
          };
          if (id.isEmpty || seenPostIds.add(id)) {
            loadedPosts.add(postItem);
          }
          if (videoUrl.isNotEmpty && (id.isEmpty || seenVibeIds.add(id))) {
            loadedVibes.add(postItem);
          }
        }
        for (final r in results[1]) {
          final id = r['id']?.toString() ?? '';
          if (id.isNotEmpty && !seenVibeIds.add(id)) continue;
          loadedVibes.add({
            'id': id,
            'image': r['thumbnail_url']?.toString() ?? '',
            'videoUrl': (r['object_key'] ?? r['video_url'])?.toString() ?? '',
            'title':
                r['caption']?.toString() ?? r['prompt']?.toString() ?? 'Vibe',
            'isVideo': '1',
            'createdAt': r['created_at']?.toString() ?? '',
          });
        }
        loadedHighlights = List<Map<String, dynamic>>.from(results[2]);
        for (final bp in results[3]) {
          final id = bp['barg_id']?.toString() ?? '';
          final media = DatabaseService.extractBargMedia(bp);
          final item = <String, String>{
            'id': id,
            'image': media.imageUrl ?? '',
            'videoUrl': media.videoUrl ?? '',
            'title': bp['barg_caption']?.toString() ?? 'Post',
            'isVideo': media.videoUrl?.isNotEmpty == true ? '1' : '0',
            'createdAt':
                (bp['barg_timestamp'] ?? bp['created_at'])?.toString() ?? '',
          };
          if (id.isEmpty || seenPostIds.add(id)) {
            loadedPosts.add(item);
          }
          if (media.videoUrl?.isNotEmpty == true &&
              (id.isEmpty || seenVibeIds.add(id))) {
            loadedVibes.add(item);
          }
        }
      }

      if (mounted) {
        setState(() {
          _posts = loadedPosts;
          _vibes = loadedVibes;
          _highlights = loadedHighlights;
          _loadingMedia = false;
          _mediaLoadError = null;
        });
      }
    } catch (error) {
      debugPrint('Could not load profile posts and Vibes: $error');
      if (mounted) {
        setState(() {
          _loadingMedia = false;
          if (_connectionStatusLoading) {
            _connectionStatusLoading = false;
            _connectionStatusUnavailable = true;
            _isPrivateLocked = true;
          }
          if (_followStatusLoading) {
            _followStatusLoading = false;
            _followStatusUnavailable = true;
          }
          _mediaLoadError = 'Could not load posts and Vibes. Check your connection and try again.';
        });
      }
    }
  }

  Widget _buildHeroImage(String src) {
    final p = effectiveProfile;
    final isBargProfile = p.id.startsWith('barg_');
    if (src.isEmpty && isBargProfile) {
      return Container(
        color: AppColors.surfaceContainerHigh,
        child: const Center(
          child: Icon(Icons.person_outline, color: AppColors.primary, size: 64),
        ),
      );
    }
    if (src.isEmpty || VyomNetworkImage.isNetworkReference(src)) {
      return VyomNetworkImage(
        imageUrl: src.isNotEmpty ? src : AssetConstants.elenaPortrait,
        fit: BoxFit.cover,
        memCacheWidth: 900,
      );
    }
    return Image.asset(
      src,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) =>
          Container(color: AppColors.surfaceContainerHigh),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = effectiveProfile;
    final isBargProfile = p.id.startsWith('barg_');
    final canDisplayProfilePhotos = _canDisplayProfilePhotos;
    final canShowInterestTags =
        isBargProfile || _completeProfile?.interestProfile != null;
    final canManageSafety =
        !widget.isPublicPreview &&
        DatabaseService.instance.isFollowableUserId(p.id) &&
        p.id != DatabaseService.instance.currentUserId;
    final canFollowProfile = canManageSafety;
    final profileSubtitle = [
      p.profession,
      p.location,
    ].where((value) => value.trim().isNotEmpty).join(' • ');

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        slivers: [
          // Hero Collapsible App Bar with Profile Image
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            leading: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_back_ios_new,
                  size: 16,
                  color: AppColors.onSurface,
                ),
              ),
              onPressed: () => Navigator.maybePop(context),
            ),
            actions: [
              IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.share,
                    size: 16,
                    color: AppColors.onSurface,
                  ),
                ),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(
                      text: 'https://www.vyomsocial.com/profile/${p.id}',
                    ),
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Profile link for ${p.name} copied to clipboard!',
                      ),
                    ),
                  );
                },
              ),
              if (canManageSafety)
                PopupMenuButton<String>(
                  icon: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.more_vert,
                      size: 16,
                      color: AppColors.onSurface,
                    ),
                  ),
                  onSelected: (val) async {
                    if (val == 'mute') {
                      final ok = await DatabaseService.instance.muteUser(p.id);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Muted ${p.name}'
                                : (DatabaseService.instance.currentUserId ==
                                          null
                                      ? 'Please sign in to mute users'
                                      : 'Could not mute ${p.name}. Please try again.'),
                          ),
                        ),
                      );
                    } else if (val == 'unfriend') {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('Remove connection?'),
                          content: Text(
                            'You and ${p.name} will no longer be connected.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, true),
                              child: const Text('Remove'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !context.mounted) return;
                      final ok = await DatabaseService.instance
                          .removeConnection(p.id);
                      if (!context.mounted) return;
                      if (!ok) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Could not remove ${p.name}. Please try again.',
                            ),
                          ),
                        );
                        return;
                      }
                      setState(() {
                        _isConnected = false;
                        _isPrivateLocked =
                            _completeProfile?.visibility?.profileVisibility ==
                            'private';
                        _connectRequestStatus = 'none';
                      });
                      await _loadUserContent();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Removed ${p.name}')),
                      );
                    } else if (val == 'block') {
                      final ok = await DatabaseService.instance.blockUser(p.id);
                      if (!context.mounted) return;
                      if (!ok) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              DatabaseService.instance.currentUserId == null
                                  ? 'Please sign in to block users'
                                  : 'Could not block ${p.name}. Please try again.',
                            ),
                          ),
                        );
                        return;
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Blocked ${p.name}')),
                      );
                      Navigator.maybePop(context);
                    } else if (val == 'report') {
                      Navigator.pushNamed(
                        context,
                        RouteNames.reportUser,
                        arguments: {
                          'reportedUserId': p.id,
                          'reportedUserName': p.name,
                        },
                      );
                    }
                  },
                  itemBuilder: (_) => [
                    if (_isConnected &&
                        p.id != DatabaseService.instance.currentUserId &&
                        !p.id.startsWith('barg_'))
                      const PopupMenuItem(
                        value: 'unfriend',
                        child: Row(
                          children: [
                            Icon(Icons.person_remove_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Remove Connection'),
                          ],
                        ),
                      ),
                    PopupMenuItem(
                      value: 'mute',
                      child: Row(
                        children: [
                          Icon(Icons.volume_off_outlined, size: 18),
                          SizedBox(width: 8),
                          Text('Mute User'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'block',
                      child: Row(
                        children: [
                          Icon(
                            Icons.block_rounded,
                            size: 18,
                            color: AppColors.error,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Block User',
                            style: TextStyle(color: AppColors.error),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'report',
                      child: Row(
                        children: [
                          Icon(
                            Icons.flag_outlined,
                            size: 18,
                            color: AppColors.error,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Report User',
                            style: TextStyle(color: AppColors.error),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (canDisplayProfilePhotos && _galleryPhotos.length > 1)
                    PageView.builder(
                      itemCount: _galleryPhotos.length,
                      onPageChanged: (idx) =>
                          setState(() => _activePhotoIndex = idx),
                      itemBuilder: (_, idx) =>
                          _buildHeroImage(_galleryPhotos[idx]),
                    )
                  else
                    _buildHeroImage(canDisplayProfilePhotos ? p.imageUrl : ''),
                  IgnorePointer(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: AppColors.cardScrimGradient,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 20,
                    left: 20,
                    right: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_galleryPhotos.length > 1) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < _galleryPhotos.length; i++)
                                Container(
                                  width: i == _activePhotoIndex ? 18 : 6,
                                  height: 6,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: i == _activePhotoIndex
                                        ? Colors.white
                                        : Colors.white54,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                        ],
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                !isBargProfile &&
                                        _completeProfileLoaded &&
                                        _completeProfile
                                                ?.visibility
                                                ?.ageVisible ==
                                            true &&
                                        p.age > 0
                                    ? '${p.name}, ${p.age}'
                                    : p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    AppTextStyles.headlineMd(
                                      color: Colors.white,
                                    ).copyWith(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            VyomVerificationBadge(
                              isVerified: p.isVerified,
                              isOfficial: p.isOfficial,
                              isPremium: p.isPremium,
                              size: 18,
                              showOfficialLabel: p.hasGoldBadge,
                              standardColor: AppColors.primaryFixed,
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        if (profileSubtitle.isNotEmpty)
                          Text(
                            profileSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySm(
                              color: Colors.white.withValues(alpha: 0.9),
                            ).copyWith(fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Edge-to-Edge Body Content (No Boxes, Compact Typography, Top Send Message)
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (p.hasGoldBadge)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF2B200B), Color(0xFF171105)],
                      ),
                    ),
                    child: Row(
                      children: [
                        VyomVerificationBadge(
                          isVerified: p.isVerified,
                          isOfficial: p.isOfficial,
                          isPremium: p.isPremium,
                          size: 17,
                          showOfficialLabel: true,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            p.isOfficial
                                ? 'Official VYOM Verified Account'
                                : 'VYOM Premium Member',
                            style: const TextStyle(
                              color: VyomOfficialTheme.goldBright,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Compact Stats + Top Primary Action Row (Send Message + Follow + Quick Actions)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Tooltip(
                            message: 'Tap to view followers',
                            child: InkWell(
                              onTap: isBargProfile
                                  ? null
                                  : () => showFollowListSheet(
                                      context,
                                      userId: p.id,
                                      showFollowers: true,
                                      title: '${p.name} • Followers',
                                    ),
                              child: Row(
                                children: [
                                  Text(
                                    _followersUnavailable
                                        ? '—'
                                        : _formatCompactCount(_followersCount),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: ThemeController.textColor(context),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Followers',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: ThemeController.subtextColor(
                                        context,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Tooltip(
                            message: 'Tap to view following',
                            child: InkWell(
                              onTap: isBargProfile
                                  ? null
                                  : () => showFollowListSheet(
                                      context,
                                      userId: p.id,
                                      showFollowers: false,
                                      title: '${p.name} • Following',
                                    ),
                              child: Row(
                                children: [
                                  Text(
                                    _followingUnavailable
                                        ? '—'
                                        : _formatCompactCount(_followingCount),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: ThemeController.textColor(context),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Following',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: ThemeController.subtextColor(
                                        context,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: ThemeController.accentColor(context)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${p.compatibilityMatch.toInt()}% Match',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: ThemeController.accentColor(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (widget.isPublicPreview)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: ThemeController.accentColor(context)
                                .withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: ThemeController.accentColor(context)
                                  .withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.visibility_outlined,
                                size: 16,
                                color: ThemeController.accentColor(context),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Public View Preview — as other VYOM members see your profile',
                                  style: AppTextStyles.labelSm(
                                    color: ThemeController.accentColor(context),
                                  ).copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: SizedBox(
                                height: 38,
                                child: Builder(
                                  builder: (context) {
                                    final isMessageBlocked = _isPrivateLocked;
                                    return ElevatedButton.icon(
                                      onPressed: isMessageBlocked
                                          ? null
                                          : () => _openChat(p),
                                      icon: Icon(
                                        isMessageBlocked
                                            ? Icons.lock_outline
                                            : Icons.chat_bubble_rounded,
                                        size: 15,
                                      ),
                                      label: Text(
                                        _isPrivateLocked &&
                                                _connectRequestStatus ==
                                                    'rejected'
                                            ? 'Request Declined'
                                            : _isPrivateLocked
                                            ? 'Connect to Message'
                                            : 'Send Message',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primary,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (canFollowProfile)
                              Expanded(
                                flex: 2,
                                child: SizedBox(
                                  height: 38,
                                  child: OutlinedButton.icon(
                                    onPressed: _followStatusLoading
                                        ? null
                                        : _followStatusUnavailable
                                        ? _refreshFollowStatus
                                        : () => _toggleFollow(p),
                                    icon: Icon(
                                      _followStatusLoading
                                          ? Icons.sync_rounded
                                          : _followStatusUnavailable
                                          ? Icons.refresh_rounded
                                          : _isFollowing
                                          ? Icons.check_rounded
                                          : Icons.person_add_alt_1_rounded,
                                      size: 14,
                                    ),
                                    label: Text(
                                      _followStatusLoading
                                          ? 'Checking…'
                                          : _followStatusUnavailable
                                          ? 'Retry'
                                          : _isFollowing
                                          ? 'Following'
                                          : 'Follow',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (!_isPrivateLocked && _canUseDating) ...[
                              const SizedBox(width: 6),
                              SizedBox(
                                height: 38,
                                width: 38,
                                child: IconButton.outlined(
                                  tooltip: 'Plan a Date',
                                  padding: EdgeInsets.zero,
                                  icon: const Icon(
                                    Icons.calendar_today_outlined,
                                    size: 16,
                                  ),
                                  onPressed: () => Navigator.pushNamed(
                                    context,
                                    RouteNames.datePlanner,
                                    arguments: {
                                      'partnerId': p.id,
                                      'partnerName': p.name,
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              SizedBox(
                                height: 38,
                                width: 38,
                                child: IconButton.outlined(
                                  tooltip: 'Like',
                                  padding: EdgeInsets.zero,
                                  icon: Icon(
                                    _isLiked
                                        ? Icons.favorite
                                        : Icons.favorite_border,
                                    size: 17,
                                    color: _isLiked
                                        ? AppColors.primary
                                        : ThemeController.accentColor(context),
                                  ),
                                  onPressed: () async {
                                    if (_isLiked) return;
                                    final result = await DatabaseService
                                        .instance
                                        .recordSwipe(
                                          targetId: p.id,
                                          action: 'like',
                                        );
                                    if (!mounted) return;
                                    if (result.success) {
                                      setState(() => _isLiked = true);
                                      if (result.matched &&
                                          result.conversationId != null) {
                                        await Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                SwipeMatchCelebrationScreen(
                                                  profile: SwipeProfile(
                                                    id: p.id,
                                                    name: p.name,
                                                    photoUrl:
                                                        p.imageUrl
                                                            .trim()
                                                            .isEmpty
                                                        ? null
                                                        : p.imageUrl,
                                                    age: p.age > 0
                                                        ? p.age
                                                        : null,
                                                    city:
                                                        p.location
                                                            .trim()
                                                            .isEmpty
                                                        ? null
                                                        : p.location,
                                                    interests: p.tags,
                                                  ),
                                                  conversationId:
                                                      result.conversationId,
                                                ),
                                          ),
                                        );
                                      }
                                    } else {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                result.errorMessage ?? 'Could not send this like. Please try again.',
                                              ),
                                            ),
                                          );
                                    }
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      if (canManageSafety) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          height: 40,
                          child: _buildConnectButton(p),
                        ),
                      ],
                    ],
                  ),
                ),

                Divider(height: 1, color: ThemeController.borderColor(context)),

                if (_isPrivateLocked) ...[
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: _buildPrivateProfileCard(p),
                  ),
                ] else ...[
                  // Quick Details Strip
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        if (p.username != null &&
                            p.username!.trim().isNotEmpty &&
                            p.profession.trim() != '@${p.username!.trim()}')
                          VyomUsernamePill(
                            username: p.username!,
                            accentColor: ThemeController.accentColor(context),
                          ),
                        _miniMeta(
                          context,
                          Icons.work_outline_rounded,
                          p.profession,
                        ),
                        if (p.location.trim().isNotEmpty)
                          _miniMeta(
                            context,
                            Icons.location_on_outlined,
                            isBargProfile || p.distanceMiles <= 0
                                ? p.location
                                : '${p.location} (${p.distanceMiles.toStringAsFixed(1)} mi)',
                          ),
                        if (!isBargProfile && p.zodiac.isNotEmpty)
                          _miniMeta(
                            context,
                            Icons.auto_awesome_outlined,
                            p.zodiac,
                          ),
                        if (!isBargProfile && p.emotionalResonance > 0)
                          _miniMeta(
                            context,
                            Icons.favorite_border_rounded,
                            'Resonance ${p.emotionalResonance.toInt()}%',
                          ),
                      ],
                    ),
                  ),

                  Divider(
                    height: 1,
                    color: ThemeController.borderColor(context),
                  ),

                  // Horizontal Scrollable About & User Details Cards
                  _buildHorizontalAboutSection(
                    context,
                    p,
                    canShowInterestTags: canShowInterestTags,
                  ),

                  // Vyom AI Match Summary
                  if (p.whyYouMatch.trim().isNotEmpty) ...[
                    Divider(
                      height: 1,
                      color: ThemeController.borderColor(context),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.only(left: 10),
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: ThemeController.accentColor(context),
                              width: 2.5,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome,
                                  size: 14,
                                  color: ThemeController.accentColor(context),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Vyom AI Match Summary',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: ThemeController.accentColor(context),
                                  ),
                                ),
                                const Spacer(),
                                GestureDetector(
                                  onTap: () => Navigator.pushNamed(
                                    context,
                                    RouteNames.synastryHeatmap,
                                    arguments: widget.profile,
                                  ),
                                  child: Text(
                                    'View Matrix',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              p.whyYouMatch,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                color: ThemeController.textColor(context),
                              ),
                            ),
                            if (_sharedInterests().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Shared: ${_sharedInterests().join(', ')}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: ThemeController.subtextColor(context),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],

                  if (!_isPrivateLocked && _highlights.isNotEmpty) ...[
                    Divider(
                      height: 1,
                      color: ThemeController.borderColor(context),
                    ),
                    _buildHighlightsStrip(context),
                  ],

                  // Posts & Vibes Grid
                  if (!_isPrivateLocked) ...[
                    Divider(
                      height: 1,
                      color: ThemeController.borderColor(context),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                      child: Row(
                        children: [
                          _buildTabChip(
                            0,
                            Icons.notes_rounded,
                            'Posts (${_textOnlyPosts.length})',
                          ),
                          const SizedBox(width: 6),
                          _buildTabChip(
                            1,
                            Icons.play_circle_outline_rounded,
                            'Vibes (${_vibes.length})',
                          ),
                          const SizedBox(width: 6),
                          _buildTabChip(
                            2,
                            Icons.photo_library_outlined,
                            'Photos (${_photoItems.length})',
                          ),
                        ],
                      ),
                    ),
                    _buildUserMediaGrid(),
                  ],
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniMeta(BuildContext context, IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: ThemeController.subtextColor(context)),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: ThemeController.textColor(context),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Future<void> _openChat(ProfileModel p) async {
    if (p.id.startsWith('barg_')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Direct messaging is available for registered VYOM members.',
          ),
        ),
      );
      return;
    }
    if (DatabaseService.instance.currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to send a message')),
      );
      return;
    }
    final convId = await DatabaseService.instance.getOrCreateConversation(p.id);
    if (!mounted) return;
    if (convId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not start this conversation. Please try again.'),
        ),
      );
      return;
    }
    Navigator.pushNamed(
      context,
      RouteNames.chatConversation,
      arguments: ChatThreadModel(
        id: convId,
        partnerId: p.id,
        senderName: p.name,
        senderAge: p.age,
        avatarUrl: p.imageUrl,
        lastMessage: '',
        timeAgo: 'Now',
        isVerified: p.isVerified,
        isOfficial: p.isOfficial,
        isPremium: p.isPremium,
        matchPercentage: p.compatibilityMatch,
      ),
    );
  }

  Future<void> _toggleFollow(ProfileModel p) async {
    if (_followStatusLoading ||
        _followStatusUnavailable ||
        !DatabaseService.instance.isFollowableUserId(p.id)) {
      return;
    }
    final wasFollowing = _isFollowing;
    setState(() {
      _isFollowing = !wasFollowing;
      _followersCount = (_followersCount + (wasFollowing ? -1 : 1)).clamp(
        0,
        999999,
      );
    });
    final ok = wasFollowing
        ? await DatabaseService.instance.unfollowUser(p.id)
        : await DatabaseService.instance.followUser(p.id);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _isFollowing = wasFollowing;
        _followersCount = (_followersCount + (wasFollowing ? 1 : -1)).clamp(
          0,
          999999,
        );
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
    }
  }

  Widget _buildConnectButton(ProfileModel profile) {
    final isIncomingRequest =
        _connectRequestStatus == 'pending' &&
        _connectRequestDirection == 'incoming';
    final isOutgoingRequest =
        _connectRequestStatus == 'pending' &&
        _connectRequestDirection == 'outgoing';
    final isSignedIn = DatabaseService.instance.currentUserId != null;

    final label = _connectionActionInProgress
        ? 'Connecting…'
        : _connectionStatusLoading
        ? 'Checking connection…'
        : _connectionStatusUnavailable
        ? isSignedIn
              ? 'Retry connection status'
              : 'Sign in to Connect'
        : _isConnected
        ? 'Connected'
        : isIncomingRequest
        ? 'Accept Connect Request'
        : isOutgoingRequest
        ? 'Request Sent'
        : _connectRequestStatus == 'pending'
        ? 'Request Pending'
        : !isSignedIn
        ? 'Sign in to Connect'
        : 'Connect';

    final VoidCallback? onPressed;
    if (_connectionActionInProgress || _connectionStatusLoading) {
      onPressed = null;
    } else if (!isSignedIn) {
      onPressed = () => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to connect with users.')),
      );
    } else if (_connectionStatusUnavailable) {
      onPressed = _loadUserContent;
    } else if (_isConnected ||
        isOutgoingRequest ||
        _connectRequestStatus == 'pending') {
      onPressed = null;
    } else if (isIncomingRequest) {
      onPressed = () => _acceptConnectRequest(profile);
    } else {
      onPressed = () => _sendConnectRequest(profile);
    }

    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(
        _connectionStatusLoading || _connectionActionInProgress
            ? Icons.sync_rounded
            : _isConnected
            ? Icons.check_circle_outline_rounded
            : isIncomingRequest
            ? Icons.person_add_alt_1_rounded
            : _connectionStatusUnavailable
            ? Icons.refresh_rounded
            : Icons.people_alt_outlined,
        size: 16,
      ),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _sendConnectRequest(ProfileModel profile) async {
    if (_connectionActionInProgress || _connectionStatusUnavailable) return;
    setState(() => _connectionActionInProgress = true);
    try {
      final result = await DatabaseService.instance.sendConnectRequestDetailed(
        profile.id,
      );
      if (!mounted) return;
      if (!result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not send connect request. Please try again.'),
          ),
        );
        return;
      }

      setState(() {
        _connectionStatusUnavailable = false;
        _connectionStatusLoading = false;
        _connectRequestStatus = result.directConnected ? 'accepted' : 'pending';
        _connectRequestDirection = result.directConnected
            ? 'accepted'
            : 'outgoing';
        _isConnected = result.directConnected;
        if (result.directConnected) _isPrivateLocked = false;
      });

      if (result.directConnected) {
        await _loadUserContent();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Connect request sent to ${profile.name}.')),
        );
      }
    } catch (error) {
      debugPrint('Could not send connect request from profile: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not send connect request. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _connectionActionInProgress = false);
    }
  }

  Future<void> _acceptConnectRequest(ProfileModel profile) async {
    if (_connectionActionInProgress) return;
    setState(() => _connectionActionInProgress = true);
    try {
      final result = await DatabaseService.instance
          .acceptConnectRequestDetailed(profile.id);
      if (!mounted) return;
      if (!result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not accept request. Please try again.'),
          ),
        );
        return;
      }

      setState(() {
        _connectionStatusUnavailable = false;
        _connectionStatusLoading = false;
        _connectRequestStatus = 'accepted';
        _connectRequestDirection = 'accepted';
        _isConnected = true;
        _isPrivateLocked = false;
      });
      await _loadUserContent();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Connected with ${profile.name}.')),
      );
    } catch (error) {
      debugPrint('Could not accept connect request from profile: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not accept request. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _connectionActionInProgress = false);
    }
  }

  Future<void> _refreshFollowStatus() async {
    final profile = effectiveProfile;
    if (!DatabaseService.instance.isFollowableUserId(profile.id)) return;
    setState(() {
      _followStatusLoading = true;
      _followStatusUnavailable = false;
    });
    final followStatus = await _fetchFollowStatus(profile.id);
    if (!mounted) return;
    setState(() {
      if (followStatus != null) _isFollowing = followStatus;
      _followStatusUnavailable = followStatus == null;
      _followStatusLoading = false;
    });
    if (followStatus == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not verify follow status. Please try again.'),
        ),
      );
    }
  }

  Widget _buildPrivateProfileCard(ProfileModel p) {
    final isPending = _connectRequestStatus == 'pending';
    final isIncomingRequest =
        isPending && _connectRequestDirection == 'incoming';
    final isRejected = _connectRequestStatus == 'rejected';
    final message = _connectionStatusUnavailable
        ? 'We could not verify access to this profile. Retry before sending a request.'
        : isIncomingRequest
        ? '${p.name} sent you a connect request. Accept it above to unlock their profile.'
        : isPending
        ? 'Your connect request is pending. Once ${p.name} accepts, their full profile, photos, and posts will unlock.'
        : isRejected
        ? 'Your connect request was declined. Full profile details remain private.'
        : '${p.name}\'s profile is private. Send a connect request to view their full profile, photos, and posts.';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ThemeController.cardColor(context),
        borderRadius: AppDimensions.roundedDefault,
        border: Border.all(
          color: ThemeController.borderColor(context),
          width: 0.8,
        ),
        boxShadow: AppDimensions.softShadow,
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: ThemeController.isDark(context)
                  ? const Color(0xFF2D223A)
                  : const Color(0xFFFFF0F4),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.lock_outline_rounded,
              color: ThemeController.accentColor(context),
              size: 26,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _connectionStatusUnavailable
                ? 'Connection Status Unavailable'
                : 'This Profile is Private',
            style: AppTextStyles.titleSm(
              color: ThemeController.textColor(context),
            ).copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySm(
              color: ThemeController.subtextColor(context),
            ),
          ),
          if (_connectionStatusUnavailable) ...[
            const SizedBox(height: 10),
            TextButton(onPressed: _loadUserContent, child: const Text('Retry')),
          ],
        ],
      ),
    );
  }

  Widget _buildTabChip(int index, IconData icon, String label) {
    final active = _selectedTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedTab = index),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active
                ? AppColors.primary
                : ThemeController.cardColor(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? AppColors.primary
                  : ThemeController.borderColor(context),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: active
                    ? Colors.white
                    : ThemeController.subtextColor(context),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: active
                      ? Colors.white
                      : ThemeController.textColor(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Map<String, String>> get _textOnlyPosts {
    return _posts.where((item) {
      final img = (item['image'] ?? '').trim();
      final video = (item['videoUrl'] ?? '').trim();
      final isVideo = item['isVideo'] == '1' && video.isNotEmpty;
      return img.isEmpty && !isVideo;
    }).toList();
  }

  List<Map<String, String>> get _photoItems {
    final seen = <String>{};
    final result = <Map<String, String>>[];
    for (final url in _galleryPhotos) {
      final clean = url.trim();
      if (clean.isEmpty || !seen.add(clean)) continue;
      result.add({
        'id': 'gallery_${result.length}',
        'image': clean,
        'videoUrl': '',
        'title': 'Photo',
        'isVideo': '0',
      });
    }
    for (final post in _posts) {
      final img = (post['image'] ?? '').trim();
      if (img.isEmpty || !seen.add(img)) continue;
      result.add({
        'id': post['id'] ?? 'post_img_${result.length}',
        'image': img,
        'videoUrl': '',
        'title': post['title'] ?? 'Photo',
        'isVideo': '0',
      });
    }
    return result;
  }

  Widget _buildHorizontalAboutSection(
    BuildContext context,
    ProfileModel p, {
    required bool canShowInterestTags,
  }) {
    final full = _completeProfile;
    final user = full?.userProfile;
    final interests = full?.interestProfile;
    final personality = full?.personalityProfile;
    final relationship = full?.relationshipPreferences;
    final prompts = (full?.prompts ?? const [])
        .where(
          (prompt) =>
              prompt.promptText.trim().isNotEmpty &&
              prompt.answer.trim().isNotEmpty,
        )
        .toList(growable: false);

    String? clean(String? raw) {
      final trimmed = raw?.trim() ?? '';
      return trimmed.isEmpty ? null : trimmed;
    }

    final currentCity = clean(user?.city) ?? clean(p.location);
    final stateCountry = [
      clean(user?.state),
      clean(user?.country),
    ].whereType<String>().join(', ');
    final hometown = clean(user?.hometown);
    final aboutBody =
        clean(user?.aboutMe) ??
        clean(user?.personalIntro) ??
        clean(user?.bio) ??
        clean(p.bio);
    final workText = [
      clean(user?.profession) ?? clean(p.profession),
      clean(user?.jobTitle),
    ].whereType<String>().toSet().join(' · ');
    final education = clean(user?.education);
    final languages = (user?.languages ?? const [])
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .join(', ');
    final allInterests = <String>{
      if (canShowInterestTags) ...p.tags,
      ...(interests?.interests ?? const []),
      ...(interests?.hobbies ?? const []),
    }.where((e) => e.trim().isNotEmpty).toList();

    final cards =
        <({String title, IconData icon, List<MapEntry<String, String>> rows})>[
          if (aboutBody != null || clean(user?.headline) != null)
            (
              title: 'About',
              icon: Icons.person_outline_rounded,
              rows: [
                if (clean(user?.headline) != null)
                  MapEntry('Headline', clean(user?.headline)!),
                if (aboutBody != null) MapEntry('Bio', aboutBody),
                if (clean(user?.thingsIEnjoy) != null)
                  MapEntry('Enjoys', clean(user?.thingsIEnjoy)!),
              ],
            ),
          if (currentCity != null ||
              stateCountry.isNotEmpty ||
              hometown != null)
            (
              title: 'Location & Roots',
              icon: Icons.location_on_outlined,
              rows: [
                if (currentCity != null) MapEntry('Current City', currentCity),
                if (stateCountry.isNotEmpty) MapEntry('Region', stateCountry),
                if (hometown != null) MapEntry('Hometown', hometown),
              ],
            ),
          if (workText.isNotEmpty || education != null || languages.isNotEmpty)
            (
              title: 'Work & Background',
              icon: Icons.work_outline_rounded,
              rows: [
                if (workText.isNotEmpty) MapEntry('Work', workText),
                if (education != null) MapEntry('Education', education),
                if (languages.isNotEmpty) MapEntry('Languages', languages),
                if (clean(user?.gender) != null)
                  MapEntry('Gender', clean(user?.gender)!),
              ],
            ),
          if (allInterests.isNotEmpty ||
              clean(p.archetype) != null ||
              clean(personality?.energyType) != null ||
              clean(relationship?.relationshipIntention) != null)
            (
              title: 'Vibe & Interests',
              icon: Icons.auto_awesome_outlined,
              rows: [
                if (allInterests.isNotEmpty)
                  MapEntry('Interests', allInterests.take(6).join(', ')),
                if (clean(p.archetype) != null)
                  MapEntry('Archetype', clean(p.archetype)!),
                if (clean(personality?.energyType) != null)
                  MapEntry('Energy', clean(personality?.energyType)!),
                if (_canUseDating &&
                    clean(relationship?.relationshipIntention) != null)
                  MapEntry(
                    'Looking for',
                    clean(relationship?.relationshipIntention)!,
                  ),
              ],
            ),
          if (prompts.isNotEmpty)
            (
              title: 'Prompts & Answers',
              icon: Icons.question_answer_outlined,
              rows: prompts
                  .map(
                    (prompt) => MapEntry(
                      prompt.promptText.trim(),
                      prompt.answer.trim(),
                    ),
                  )
                  .toList(growable: false),
            ),
        ];

    if (cards.isEmpty) return const SizedBox.shrink();

    final borderCol = ThemeController.borderColor(context);
    final cardCol = ThemeController.surfaceLow(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Row(
            children: [
              Text(
                'About & Details',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: textCol,
                ),
              ),
              const Spacer(),
              Text(
                'Swipe →',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: subCol,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 158,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            itemCount: cards.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, idx) {
              final card = cards[idx];
              return Container(
                width: 248,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardCol,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderCol, width: 0.7),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(card.icon, size: 15, color: accentCol),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            card.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: textCol,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: card.rows
                              .map(
                                (r) => Padding(
                                  padding: const EdgeInsets.only(bottom: 5),
                                  child: RichText(
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    text: TextSpan(
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        height: 1.35,
                                        color: textCol,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: '${r.key}: ',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: subCol,
                                          ),
                                        ),
                                        TextSpan(text: r.value),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Divider(height: 1, color: borderCol),
      ],
    );
  }

  Widget _buildUserMediaGrid() {
    if (_loadingMedia) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_mediaLoadError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
        child: Column(
          children: [
            Text(
              _mediaLoadError!,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(
                color: ThemeController.subtextColor(context),
              ),
            ),
            TextButton(onPressed: _loadUserContent, child: const Text('Retry')),
          ],
        ),
      );
    }

    final items = switch (_selectedTab) {
      0 => _textOnlyPosts,
      1 => _vibes,
      _ => _photoItems,
    };
    if (items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
        decoration: BoxDecoration(
          color: ThemeController.cardColor(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ThemeController.borderColor(context)),
        ),
        child: Center(
          child: Text(
            switch (_selectedTab) {
              0 => 'No text posts yet',
              1 => 'No Vibes yet',
              _ => 'No photos yet',
            },
            style: AppTextStyles.bodySm(
              color: ThemeController.subtextColor(context),
            ),
          ),
        ),
      );
    }

    if (_selectedTab == 0) {
      final mediaFeedItems = _toProfileMediaItems(
        items,
        effectiveProfile: effectiveProfile,
        isPhotos: false,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var idx = 0; idx < items.length; idx++)
            _buildTwitterPostCard(
              context,
              item: items[idx],
              index: idx,
              feedItems: mediaFeedItems,
              effectiveProfile: effectiveProfile,
            ),
        ],
      );
    }

    final mediaItems = items;
    final feedItems = _toProfileMediaItems(
      mediaItems,
      effectiveProfile: effectiveProfile,
      isPhotos: _selectedTab == 2,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
            childAspectRatio: 0.85,
          ),
          itemCount: mediaItems.length,
          itemBuilder: (context, index) {
            final item = mediaItems[index];
            final img = item['image'] ?? '';
            final isVideo = item['isVideo'] == '1';
            final relTime = PostTimestampFormatter.formatRelative(
              item['createdAt'],
            );
            return GestureDetector(
              onTap: () {
                if (_selectedTab == 1) {
                  _openUserVibesFeed(
                    initialIndex: index,
                    effectiveProfile: effectiveProfile,
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ProfileMediaDetailScreen(
                        item: feedItems[index],
                        items: feedItems,
                        initialIndex: index,
                        ownerAvatarUrl: _galleryPhotos.isNotEmpty
                            ? _galleryPhotos.first
                            : effectiveProfile.imageUrl,
                        ownerUsername: effectiveProfile.username,
                      ),
                    ),
                  );
                }
              },
                child: Container(
                  decoration: BoxDecoration(
                    color: ThemeController.cardColor(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: ThemeController.borderColor(context),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (img.isNotEmpty)
                        VyomNetworkImage(
                          imageUrl: img,
                          fit: BoxFit.cover,
                          memCacheWidth: 280,
                        ),
                      if (isVideo)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      if (relTime.isNotEmpty)
                        Positioned(
                          bottom: 6,
                          left: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              relTime,
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  List<ProfileMediaItem> _toProfileMediaItems(
    List<Map<String, String>> rawItems, {
    required ProfileModel effectiveProfile,
    required bool isPhotos,
  }) {
    return rawItems.map((item) {
      final img = (item['image'] ?? '').trim();
      final video = (item['videoUrl'] ?? '').trim();
      final hasVideo = item['isVideo'] == '1' && video.isNotEmpty;
      return ProfileMediaItem(
        id: item['id'] ?? '',
        ownerId: effectiveProfile.id,
        ownerName: effectiveProfile.name,
        caption: item['title'] ?? '',
        imageUrl: isPhotos ? img : (hasVideo ? '' : img),
        videoUrl: hasVideo ? video : '',
        thumbnailUrl: hasVideo ? img : '',
        createdAt: item['createdAt'] ?? '',
      );
    }).toList();
  }

  Widget _buildTwitterPostCard(
    BuildContext context, {
    required Map<String, String> item,
    required int index,
    required List<ProfileMediaItem> feedItems,
    required ProfileModel effectiveProfile,
  }) {
    final postId = item['id'] ?? '';
    final relTime = PostTimestampFormatter.formatRelative(item['createdAt']);
    final isLiked = _likedPostIds.contains(postId);
    final isSaved = _savedPostIds.contains(postId);
    final avatarUrl = _galleryPhotos.isNotEmpty
        ? _galleryPhotos.first
        : effectiveProfile.imageUrl;
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final username = (effectiveProfile.username ?? '').trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ProfileMediaDetailScreen(
              item: feedItems[index],
              items: feedItems,
              initialIndex: index,
              ownerAvatarUrl: avatarUrl,
              ownerUsername: username.isNotEmpty ? username : null,
            ),
          ),
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: ThemeController.cardColor(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ThemeController.borderColor(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipOval(
                    child: SizedBox(
                      width: 36,
                      height: 36,
                      child: avatarUrl.trim().isNotEmpty
                          ? VyomNetworkImage(
                              imageUrl: avatarUrl,
                              fit: BoxFit.cover,
                              memCacheWidth: 96,
                            )
                          : Container(
                              color: AppColors.primary.withValues(alpha: 0.14),
                              alignment: Alignment.center,
                              child: Text(
                                effectiveProfile.name.isNotEmpty
                                    ? effectiveProfile.name[0].toUpperCase()
                                    : 'V',
                                style: AppTextStyles.titleSm(
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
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
                                effectiveProfile.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.titleSm(color: textCol),
                              ),
                            ),
                            if (effectiveProfile.hasVerifiedBadge ||
                                effectiveProfile.isPremium) ...[
                              const SizedBox(width: 4),
                              VyomVerificationBadge(
                                isVerified: effectiveProfile.hasVerifiedBadge,
                                isOfficial: effectiveProfile.isOfficial,
                                isPremium: effectiveProfile.isPremium,
                                size: 14,
                              ),
                            ],
                          ],
                        ),
                        if (username.isNotEmpty || relTime.isNotEmpty)
                          Text(
                            [
                              if (username.isNotEmpty) '@$username',
                              if (relTime.isNotEmpty) relTime,
                            ].join(' · '),
                            style: TextStyle(fontSize: 11.5, color: subCol),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                item['title'] ?? '',
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.45,
                  color: textCol,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _toggleProfilePostLike(postId),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isLiked ? Icons.favorite : Icons.favorite_border,
                            size: 18,
                            color: isLiked ? AppColors.error : subCol,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isLiked ? 'Liked' : 'Like',
                            style: TextStyle(
                              fontSize: 12,
                              color: isLiked ? AppColors.error : subCol,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _openProfilePostComments(postId),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 17,
                            color: subCol,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Comment',
                            style: TextStyle(fontSize: 12, color: subCol),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _toggleProfilePostSave(postId),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Icon(
                        isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        size: 19,
                        color: isSaved ? AppColors.primary : subCol,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleProfilePostLike(String postId) async {
    if (postId.isEmpty || _pendingLikePostIds.contains(postId)) return;
    final wasLiked = _likedPostIds.contains(postId);
    setState(() {
      _pendingLikePostIds.add(postId);
      if (wasLiked) {
        _likedPostIds.remove(postId);
      } else {
        _likedPostIds.add(postId);
      }
    });
    try {
      final ok = await DatabaseService.instance.toggleExplorePostLike(
        postId,
        !wasLiked,
      );
      if (!ok && mounted) {
        setState(() {
          if (wasLiked) {
            _likedPostIds.add(postId);
          } else {
            _likedPostIds.remove(postId);
          }
        });
      }
    } finally {
      if (mounted) setState(() => _pendingLikePostIds.remove(postId));
    }
  }

  Future<void> _toggleProfilePostSave(String postId) async {
    if (postId.isEmpty) return;
    final wasSaved = _savedPostIds.contains(postId);
    setState(() {
      if (wasSaved) {
        _savedPostIds.remove(postId);
      } else {
        _savedPostIds.add(postId);
      }
    });
    final ok = await DatabaseService.instance.togglePostBookmark(
      postId,
      !wasSaved,
    );
    if (!ok && mounted) {
      setState(() {
        if (wasSaved) {
          _savedPostIds.add(postId);
        } else {
          _savedPostIds.remove(postId);
        }
      });
    }
  }

  Future<void> _openProfilePostComments(String postId) async {
    if (postId.isEmpty) return;
    final commentCtrl = TextEditingController();
    var comments = await DatabaseService.instance.fetchExploreComments(postId);
    if (!mounted) {
      commentCtrl.dispose();
      return;
    }
    var submitting = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ThemeController.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Comments (${comments.length})',
                  style: AppTextStyles.titleSm(
                    color: ThemeController.textColor(ctx),
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: comments.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            'No comments yet. Be the first to reply!',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodySm(
                              color: ThemeController.subtextColor(ctx),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: comments.length,
                          separatorBuilder: (_, _) => const Divider(height: 12),
                          itemBuilder: (_, idx) {
                            final c = comments[idx];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c['author_name']?.toString() ?? 'Member',
                                  style: AppTextStyles.labelSm(
                                    color: ThemeController.textColor(ctx),
                                  ).copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  c['content']?.toString() ?? '',
                                  style: AppTextStyles.bodySm(
                                    color: ThemeController.textColor(ctx),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: commentCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Write a reply...',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.send_rounded, color: AppColors.primary),
                      onPressed: submitting
                          ? null
                          : () async {
                              final text = commentCtrl.text.trim();
                              if (text.isEmpty) return;
                              submitting = true;
                              final ok = await DatabaseService.instance
                                  .addExploreComment(postId, text);
                              if (ok) {
                                commentCtrl.clear();
                                comments = await DatabaseService.instance
                                    .fetchExploreComments(postId);
                                if (ctx.mounted) setSheetState(() {});
                              }
                              submitting = false;
                            },
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    commentCtrl.dispose();
  }

  void _openUserVibesFeed({
    required int initialIndex,
    required ProfileModel effectiveProfile,
  }) {
    final avatar = _galleryPhotos.isNotEmpty
        ? _galleryPhotos.first
        : effectiveProfile.imageUrl;
    final userVibes = _vibes.map((v) {
      return VibeItem(
        id: v['id'] ?? '',
        userName: effectiveProfile.name,
        age: effectiveProfile.age,
        creatorId: effectiveProfile.id,
        profession: effectiveProfile.profession,
        location: effectiveProfile.location,
        compatibility: effectiveProfile.compatibilityMatch.round(),
        prompt: v['title'] ?? '',
        audioTrack: 'Original Audio',
        avatarUrl: avatar,
        thumbnailUrl: (v['image'] ?? '').trim().isNotEmpty ? v['image'] : null,
        videoUrl: (v['videoUrl'] ?? '').trim().isNotEmpty
            ? v['videoUrl']
            : null,
        interestTags: effectiveProfile.tags,
        likes: 0,
        comments: 0,
        fallbackColor: AppColors.primary,
        authorProfile: effectiveProfile,
      );
    }).toList();

    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => VibeScreen(
          isTabActive: true,
          initialUserVibes: userVibes,
          initialIndex: initialIndex,
          scopedUserName: effectiveProfile.name,
        ),
      ),
    );
  }

  List<String> _sharedInterests() {
    final myTags = <String>{
      ...?ProfileService.instance.cachedProfile?.interestProfile?.interests,
      ...?ProfileService.instance.cachedProfile?.interestProfile?.hobbies,
    }.map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toSet();
    if (myTags.isEmpty) return const [];
    final theirTags = <String>[
      ...?_completeProfile?.interestProfile?.interests,
      ...?_completeProfile?.interestProfile?.hobbies,
      ...effectiveProfile.tags,
    ];
    final shared = <String>[];
    final seen = <String>{};
    for (final tag in theirTags) {
      final norm = tag.trim().toLowerCase();
      if (myTags.contains(norm) && seen.add(norm)) {
        shared.add(tag.trim());
      }
    }
    return shared.take(5).toList();
  }

  Widget _buildHighlightsStrip(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Highlights',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: ThemeController.textColor(context),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 84,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _highlights.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, index) {
                final h = _highlights[index];
                final title = h['title']?.toString().trim() ?? 'Highlight';
                final mediaUrl = h['media_url']?.toString().trim() ?? '';
                return SizedBox(
                  width: 64,
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                        child: ClipOval(
                          child: VyomNetworkImage(
                            imageUrl: mediaUrl,
                            fit: BoxFit.cover,
                            memCacheWidth: 160,
                            errorWidget: Container(
                              color: AppColors.primaryFixed,
                              child: const Icon(
                                Icons.auto_awesome,
                                size: 20,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: ThemeController.textColor(context),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static bool _isVideoUrl(String url) {
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
    return ['.mp4', '.mov', '.m4v', '.webm'].any(path.endsWith);
  }
}
