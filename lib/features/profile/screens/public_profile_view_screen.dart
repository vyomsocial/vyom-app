import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_media_item.dart';
import '../widgets/follow_list_sheet.dart';

class PublicProfileViewScreen extends StatefulWidget {
  const PublicProfileViewScreen({super.key});

  @override
  State<PublicProfileViewScreen> createState() =>
      _PublicProfileViewScreenState();
}

class _PublicProfileViewScreenState extends State<PublicProfileViewScreen> {
  int _selectedGridTab = 0; // 0: Posts, 1: Vibes, 2: Reposts
  Map<String, dynamic>? _legacyProfile;
  List<Map<String, dynamic>> _userPosts = [];
  List<Map<String, dynamic>> _userVibes = [];
  List<Map<String, dynamic>> _userReposts = [];
  int _followersCount = 0;
  int _followingCount = 0;
  bool _followStatsUnavailable = false;
  bool _isUpdatingCover = false;
  bool _loadingGrid = true;

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.followStatsChanges.addListener(
      _refreshFollowStats,
    );
    _loadPublicData();
  }

  @override
  void dispose() {
    DatabaseService.instance.followStatsChanges.removeListener(
      _refreshFollowStats,
    );
    super.dispose();
  }

  Future<void> _refreshFollowStats() async {
    final uid = DatabaseService.instance.currentUserId;
    if (uid == null) return;
    try {
      final stats = await DatabaseService.instance.fetchFollowStats(uid);
      if (!mounted) return;
      setState(() {
        _followersCount = stats.followers;
        _followingCount = stats.following;
        _followStatsUnavailable = false;
      });
    } catch (error) {
      debugPrint('Could not refresh public profile follow counts: $error');
      if (!mounted) return;
      setState(() => _followStatsUnavailable = true);
    }
  }

  Future<void> _loadPublicData() async {
    try {
      final uid = DatabaseService.instance.currentUserId;
      final results = await Future.wait([
        DatabaseService.instance.fetchCurrentProfile(),
        DatabaseService.instance.fetchCommunityPosts(),
        DatabaseService.instance.fetchVyomReels(),
      ]);
      final profile = results[0] as Map<String, dynamic>?;
      final allPosts = results[1] as List<Map<String, dynamic>>;
      final allReels = results[2] as List<Map<String, dynamic>>;
      ({int followers, int following})? stats;
      if (uid != null) {
        try {
          stats = await DatabaseService.instance.fetchFollowStats(uid);
        } catch (error) {
          debugPrint('Could not load public profile follow counts: $error');
        }
      }

      final myPosts = uid == null
          ? <Map<String, dynamic>>[]
          : allPosts.where((p) => p['user_id']?.toString() == uid).toList();
      final myVibes = uid == null
          ? <Map<String, dynamic>>[]
          : allReels.where((r) => r['user_id']?.toString() == uid).toList();
      final myReposts = myPosts
          .where(
            (p) =>
                p['is_repost'] == true ||
                (p['category']?.toString().toLowerCase() == 'repost'),
          )
          .toList();

      if (mounted) {
        setState(() {
          _legacyProfile = profile;
          _userPosts = myPosts;
          _userVibes = myVibes;
          _userReposts = myReposts;
          _followersCount = stats?.followers ?? 0;
          _followingCount = stats?.following ?? 0;
          _followStatsUnavailable = uid != null && stats == null;
          _loadingGrid = false;
        });
      }
    } catch (error) {
      debugPrint('Error loading public profile: $error');
      if (mounted) setState(() => _loadingGrid = false);
    }
  }

  Future<void> _pickAndUploadCover() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) return;
      setState(() => _isUpdatingCover = true);
      final bytes = await picked.readAsBytes();
      final ext = picked.path.split('.').last;
      final url = await DatabaseService.instance.uploadCoverPhoto(
        bytes: bytes,
        extension: ext,
      );
      if (!mounted) return;
      if (url != null) {
        await _loadPublicData();
      }
      if (mounted) {
        setState(() => _isUpdatingCover = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              url != null
                  ? 'Cover photo updated!'
                  : 'Failed to upload cover photo.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _isUpdatingCover = false);
    }
  }

  Future<void> _removeCover() async {
    setState(() => _isUpdatingCover = true);
    final ok = await DatabaseService.instance.removeCoverPhoto();
    if (ok) await _loadPublicData();
    if (!mounted) return;
    setState(() => _isUpdatingCover = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Cover photo removed.' : 'Could not remove cover photo.',
        ),
      ),
    );
  }

  void _showCoverActionsSheet() {
    final hasCover =
        _legacyProfile?['cover_url']?.toString().isNotEmpty == true;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppColors.primary,
              ),
              title: Text(hasCover ? 'Change Cover Photo' : 'Add Cover Photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndUploadCover();
              },
            ),
            if (hasCover)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Remove Cover Photo',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _removeCover();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ProfileService.instance.cachedProfile;
    final user = profile?.userProfile;
    final visibility = profile?.visibility;
    final interest = profile?.interestProfile;
    final prompts = profile?.prompts ?? [];

    final String displayName = (user?.displayName?.trim().isNotEmpty == true)
        ? user!.displayName!
        : (_legacyProfile?['full_name']?.toString().trim().isNotEmpty == true)
        ? _legacyProfile!['full_name'].toString().trim()
        : 'VYOM Member';
    final int? age = (visibility?.ageVisible != false)
        ? (user?.age ?? (_legacyProfile?['age'] as int?))
        : null;
    final String city = (user?.city?.trim().isNotEmpty == true)
        ? user!.city!
        : (_legacyProfile?['city']?.toString() ??
              _legacyProfile?['location']?.toString() ??
              'India');
    final String profession = (user?.profession?.trim().isNotEmpty == true)
        ? user!.profession!
        : (_legacyProfile?['profession']?.toString() ?? 'VYOM Member');
    final String headline = (user?.headline?.trim().isNotEmpty == true)
        ? user!.headline!
        : '$profession • $city';
    final String bio = (user?.bio?.trim().isNotEmpty == true)
        ? user!.bio!
        : (user?.shortBio?.trim().isNotEmpty == true)
        ? user!.shortBio!
        : (_legacyProfile?['bio']?.toString().trim().isNotEmpty == true)
        ? _legacyProfile!['bio'].toString().trim()
        : 'Exploring meaningful connections on VYOM.';

    String? primaryPhotoPath;
    if (profile != null && profile.media.isNotEmpty) {
      final p = profile.media.firstWhere(
        (m) => m.isPrimary,
        orElse: () => profile.media.first,
      );
      primaryPhotoPath = p.storageReference;
    }
    if ((primaryPhotoPath == null || primaryPhotoPath.isEmpty) &&
        _legacyProfile != null) {
      final legacyAvatar = _legacyProfile!['avatar_url']?.toString() ?? '';
      if (legacyAvatar.isNotEmpty) {
        primaryPhotoPath = legacyAvatar;
      } else if (_legacyProfile!['avatar_urls'] is List &&
          (_legacyProfile!['avatar_urls'] as List).isNotEmpty) {
        primaryPhotoPath = (_legacyProfile!['avatar_urls'] as List).first
            .toString();
      }
    }

    final cardCol = ThemeController.cardColor(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);
    final surfaceLowCol = ThemeController.surfaceLow(context);
    final isDark = ThemeController.isDark(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: cardCol,
        elevation: 0,
        title: Text(
          'Public Profile Preview',
          style: AppTextStyles.titleSm(color: textCol),
        ),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: textCol,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadPublicData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Compact full-bleed public preview strip
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                color: surfaceLowCol,
                child: Row(
                  children: [
                    Icon(Icons.visibility_outlined, color: accentCol, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Public Preview — How other VYOM members see your profile',
                        style: AppTextStyles.labelSm(color: subCol),
                      ),
                    ),
                  ],
                ),
              ),

              // Edge-to-edge Hero Header (No Boxed Card)
              Builder(
                builder: (context) {
                  final bool isOfficial =
                      _legacyProfile?['is_official'] == true;
                  final bool isPremium = _legacyProfile?['is_premium'] == true;
                  final bool hasGold = isOfficial || isPremium;
                  final bool isVerified =
                      hasGold || _legacyProfile?['is_verified'] == true;
                  return Container(
                    width: double.infinity,
                    color: hasGold && !isDark
                        ? const Color(0xFFFFFCF2)
                        : Colors.transparent,
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.bottomCenter,
                          children: [
                            SizedBox(
                              height: 145,
                              width: double.infinity,
                              child:
                                  VyomNetworkImage.isNetworkReference(
                                    _legacyProfile?['cover_url']?.toString() ??
                                        '',
                                  )
                                  ? VyomNetworkImage(
                                      imageUrl: _legacyProfile!['cover_url']
                                          .toString(),
                                      width: double.infinity,
                                      height: 145,
                                      fit: BoxFit.cover,
                                      memCacheWidth: 900,
                                    )
                                  : Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: hasGold
                                              ? const [
                                                  Color(0xFF1A1205),
                                                  Color(0xFF5C420E),
                                                  Color(0xFFD4AF37),
                                                ]
                                              : const [
                                                  AppColors.primaryPressed,
                                                  AppColors.primary,
                                                  AppColors.primaryLight,
                                                ],
                                        ),
                                      ),
                                    ),
                            ),
                            Positioned(
                              right: 12,
                              top: 12,
                              child: InkWell(
                                onTap: _isUpdatingCover
                                    ? null
                                    : _showCoverActionsSheet,
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.6),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_isUpdatingCover)
                                        const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      else
                                        const Icon(
                                          Icons.photo_camera_outlined,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      const SizedBox(width: 5),
                                      Text(
                                        (_legacyProfile?['cover_url']
                                                    ?.toString()
                                                    .isNotEmpty ==
                                                true)
                                            ? 'Edit Cover'
                                            : 'Add Cover',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: -44,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: hasGold ? null : cardCol,
                                  gradient: hasGold
                                      ? VyomOfficialTheme.goldAvatarRingGradient
                                      : null,
                                  shape: BoxShape.circle,
                                ),
                                child: ClipOval(
                                  child:
                                      primaryPhotoPath != null &&
                                          VyomNetworkImage.isNetworkReference(
                                            primaryPhotoPath,
                                          )
                                      ? VyomNetworkImage(
                                          imageUrl: primaryPhotoPath,
                                          width: 88,
                                          height: 88,
                                          fit: BoxFit.cover,
                                          memCacheWidth: 220,
                                        )
                                      : primaryPhotoPath != null &&
                                            primaryPhotoPath.startsWith(
                                              'assets/',
                                            )
                                      ? Image.asset(
                                          primaryPhotoPath,
                                          width: 88,
                                          height: 88,
                                          fit: BoxFit.cover,
                                        )
                                      : (primaryPhotoPath != null &&
                                            !kIsWeb &&
                                            File(primaryPhotoPath).existsSync())
                                      ? Image.file(
                                          File(primaryPhotoPath),
                                          width: 88,
                                          height: 88,
                                          fit: BoxFit.cover,
                                        )
                                      : VyomNetworkImage(
                                          imageUrl: AssetConstants.mayaPortrait,
                                          width: 88,
                                          height: 88,
                                          fit: BoxFit.cover,
                                          memCacheWidth: 220,
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 56, 20, 20),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      age != null
                                          ? '$displayName, $age'
                                          : displayName,
                                      style: AppTextStyles.headlineMd(
                                        color: textCol,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  if (isVerified)
                                    VyomVerificationBadge(
                                      isVerified: isVerified,
                                      isOfficial: isOfficial,
                                      isPremium: isPremium,
                                      size: 20,
                                      showOfficialLabel: hasGold,
                                      standardColor: accentCol,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$city • $profession',
                                style: AppTextStyles.bodySm(color: subCol),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                headline,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: accentCol,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 16),
                              // Followers & Following Row
                              Row(
                                children: [
                                  Expanded(
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () {
                                        final uid = DatabaseService
                                            .instance
                                            .currentUserId;
                                        if (uid != null) {
                                          showFollowListSheet(
                                            context,
                                            userId: uid,
                                            showFollowers: true,
                                            title: 'Followers',
                                          ).then((_) => _loadPublicData());
                                        }
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: surfaceLowCol,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: _buildStatCounter(
                                          'Followers',
                                          _followStatsUnavailable
                                              ? null
                                              : _followersCount,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () {
                                        final uid = DatabaseService
                                            .instance
                                            .currentUserId;
                                        if (uid != null) {
                                          showFollowListSheet(
                                            context,
                                            userId: uid,
                                            showFollowers: false,
                                            title: 'Following',
                                          ).then((_) => _loadPublicData());
                                        }
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: surfaceLowCol,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: _buildStatCounter(
                                          'Following',
                                          _followStatsUnavailable
                                              ? null
                                              : _followingCount,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  _buildStatCounter('Posts', _userPosts.length),
                                  _buildStatCounter('Vibes', _userVibes.length),
                                  _buildStatCounter(
                                    'Reposts',
                                    _userReposts.length,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              Divider(height: 1, color: borderCol),

              // About (Edge-to-edge, non-boxed)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('About', style: AppTextStyles.titleSm(color: textCol)),
                    const SizedBox(height: 6),
                    Text(bio, style: AppTextStyles.bodyMd(color: textCol)),
                  ],
                ),
              ),
              if (interest != null && interest.interests.isNotEmpty) ...[
                Divider(height: 1, color: borderCol),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Interests',
                        style: AppTextStyles.titleSm(color: textCol),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: interest.interests
                            .take(10)
                            .map(
                              (tag) => Chip(
                                label: Text(
                                  tag,
                                  style: AppTextStyles.labelSm(color: textCol),
                                ),
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                backgroundColor: surfaceLowCol,
                                side: BorderSide(color: borderCol),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ],
              if (prompts.isNotEmpty) ...[
                Divider(height: 1, color: borderCol),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Prompts',
                        style: AppTextStyles.titleSm(color: textCol),
                      ),
                      const SizedBox(height: 8),
                      ...prompts
                          .take(3)
                          .map(
                            (pr) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.only(left: 10),
                                decoration: BoxDecoration(
                                  border: Border(
                                    left: BorderSide(
                                      color: accentCol,
                                      width: 2.5,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      pr.promptText,
                                      style: AppTextStyles.labelSm(
                                        color: subCol,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      pr.answer,
                                      style: AppTextStyles.bodyMd(
                                        color: textCol,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ],
              Divider(height: 1, color: borderCol),
              const SizedBox(height: 10),

              // Posts / Vibes / Reposts 3-Column Grid
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _buildGridTabButton(0, Icons.grid_on_rounded, 'Posts'),
                    const SizedBox(width: 8),
                    _buildGridTabButton(
                      1,
                      Icons.play_circle_outline_rounded,
                      'Vibes',
                    ),
                    const SizedBox(width: 8),
                    _buildGridTabButton(2, Icons.repeat_rounded, 'Reposts'),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _buildContentGrid(),
              const SizedBox(height: 20),

              // Passions (if visible)
              if (visibility?.interestsVisible != 'hidden' &&
                  interest?.interests.isNotEmpty == true) ...[
                Text(
                  'Passions & Resonance',
                  style: AppTextStyles.titleSm(
                    color: ThemeController.textColor(context),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: interest!.interests.map((it) {
                    return Chip(
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerLow,
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      label: Text(it),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
              ],

              // Prompts
              if (prompts.isNotEmpty) ...[
                Text(
                  'Prompts & Answers',
                  style: AppTextStyles.titleSm(
                    color: ThemeController.textColor(context),
                  ),
                ),
                const SizedBox(height: 8),
                ...prompts.map((pr) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: ThemeController.cardColor(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: ThemeController.borderColor(context),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pr.promptText,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          pr.answer,
                          style: AppTextStyles.bodyMd(
                            color: ThemeController.textColor(context),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
              const SizedBox(height: 20),

              // Private Sections indicator
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      color: AppColors.tertiary,
                      size: 22,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Dating preferences, contact information, and exact dates are kept strictly private under the Zero-Exposure Protocol.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.tertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCounter(String label, int? count) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          count?.toString() ?? '—',
          style: AppTextStyles.titleSm(
            color: ThemeController.textColor(context),
          ).copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          style: AppTextStyles.labelSm(
            color: ThemeController.subtextColor(context),
          ),
        ),
      ],
    );
  }

  Widget _buildGridTabButton(int index, IconData icon, String label) {
    final active = _selectedGridTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedGridTab = index),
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
              const SizedBox(width: 5),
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

  Widget _buildContentGrid() {
    if (_loadingGrid) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final items = _selectedGridTab == 0
        ? _userPosts
        : _selectedGridTab == 1
        ? _userVibes
        : _userReposts;

    if (items.isEmpty) {
      final emptyText = _selectedGridTab == 0
          ? 'No posts shared yet'
          : _selectedGridTab == 1
          ? 'No Vibe reels uploaded yet'
          : 'No reposts yet';
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        decoration: BoxDecoration(
          color: ThemeController.cardColor(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ThemeController.borderColor(context)),
        ),
        child: Column(
          children: [
            Icon(
              _selectedGridTab == 1
                  ? Icons.videocam_outlined
                  : _selectedGridTab == 2
                  ? Icons.repeat_rounded
                  : Icons.photo_library_outlined,
              size: 30,
              color: ThemeController.subtextColor(context),
            ),
            const SizedBox(height: 8),
            Text(
              emptyText,
              style: AppTextStyles.bodySm(
                color: ThemeController.subtextColor(context),
              ),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
        childAspectRatio: 0.85,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final isVibe = _selectedGridTab == 1;
        final imageUrl = isVibe
            ? (item['thumbnail_url']?.toString() ?? '')
            : (item['media_url']?.toString() ?? '');
        final title = isVibe
            ? (item['caption']?.toString() ??
                  item['prompt']?.toString() ??
                  'Vibe')
            : (item['title']?.toString() ??
                  item['content']?.toString() ??
                  'Post');
        final explicitVideoUrl = item['video_url']?.toString() ?? '';
        final videoUrl = explicitVideoUrl.isNotEmpty
            ? explicitVideoUrl
            : (!isVibe && _isVideoUrl(imageUrl) ? imageUrl : '');
        final ownerName =
            ProfileService.instance.cachedProfile?.userProfile?.displayName ??
            _legacyProfile?['full_name']?.toString() ??
            'VYOM Member';

        return GestureDetector(
          onTap: () => Navigator.pushNamed(
            context,
            RouteNames.profileMediaDetail,
            arguments: ProfileMediaItem(
              id: item['id']?.toString() ?? '',
              ownerId:
                  item['user_id']?.toString() ??
                  DatabaseService.instance.currentUserId ??
                  '',
              ownerName: ownerName,
              caption: title,
              imageUrl: videoUrl.isNotEmpty ? '' : imageUrl,
              videoUrl: videoUrl,
              thumbnailUrl: isVibe ? imageUrl : '',
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (imageUrl.isNotEmpty)
                  VyomNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 300,
                  )
                else
                  Container(
                    color: context.vyomColors.primarySoft,
                    padding: const EdgeInsets.all(8),
                    child: Center(
                      child: Text(
                        title,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: context.vyomColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                if (isVibe)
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
                        size: 14,
                        color: Colors.white,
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

  static bool _isVideoUrl(String url) {
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
    return ['.mp4', '.mov', '.m4v', '.webm'].any(path.endsWith);
  }
}
