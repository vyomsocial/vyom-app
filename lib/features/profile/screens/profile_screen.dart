import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/ai/vyom_intelligence_programs.dart';
import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/services/app_permission_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/count_formatter.dart';
import '../../../core/utils/post_timestamp_formatter.dart';
import '../../../core/utils/profile_completion.dart';
import '../../../core/widgets/brand/vyom_verification_badge.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../core/widgets/navigation/custom_app_bar.dart';
import '../../../core/widgets/states/vyom_skeleton.dart';
import '../../../models/complete_user_profile_model.dart';
import '../../../models/profile_media_item.dart';
import '../../../models/profile_model.dart';
import '../widgets/follow_list_sheet.dart';
import '../widgets/vyom_username_pill.dart';
import 'profile_detail_screen.dart';

/// VYOM Profile Screen (Primary Tab 5)
/// Fully upgraded with multi-section display, completion engine, and live repository synchronization.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  CompleteUserProfile? _completeProfile;
  Map<String, dynamic>? _legacyProfile;
  bool _isLoading = true;
  bool _isAdultEligible = false;
  int _followersCount = 0;
  int _followingCount = 0;
  bool _followersUnavailable = false;
  bool _followingUnavailable = false;
  bool _isUpdatingCover = false;
  String? _coverUrl;

  String get _effectiveCoverUrl {
    if (_coverUrl != null && _coverUrl!.isNotEmpty) return _coverUrl!;
    final leg = _legacyProfile?['cover_url']?.toString() ?? '';
    if (leg.isNotEmpty) return leg;
    final meta =
        AuthService.instance.currentUser?.userMetadata?['cover_url']
            ?.toString() ??
        '';
    return meta;
  }

  List<Map<String, dynamic>> _myPosts = [];
  List<Map<String, dynamic>> _savedPosts = [];
  List<Map<String, dynamic>> _highlights = [];

  // AI Profile Insights (P09)
  ProfileQualityReport? _aiReport;
  bool _aiInsightsLoading = false;
  String? _aiInsightsError;

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.followStatsChanges.addListener(
      _refreshFollowStats,
    );
    _loadAllProfileData();
  }

  @override
  void dispose() {
    DatabaseService.instance.followStatsChanges.removeListener(
      _refreshFollowStats,
    );
    super.dispose();
  }

  Future<void> _refreshFollowStats() async {
    final myId = DatabaseService.instance.currentUserId;
    if (myId == null) return;
    try {
      final stats = await DatabaseService.instance.fetchFollowStats(myId);
      if (!mounted) return;
      setState(() {
        _followersCount = stats.followers;
        _followingCount = stats.following;
        _followersUnavailable = false;
        _followingUnavailable = false;
      });
    } catch (error) {
      debugPrint('Could not refresh my profile follow counts: $error');
      if (!mounted) return;
      setState(() {
        _followersUnavailable = true;
        _followingUnavailable = true;
      });
    }
  }

  Future<void> _loadAllProfileData() async {
    if (_completeProfile == null && _legacyProfile == null) {
      setState(() => _isLoading = true);
    }
    try {
      final myId = DatabaseService.instance.currentUserId;
      final results = await Future.wait([
        ProfileService.instance.initialize(),
        DatabaseService.instance.fetchCurrentProfile(),
        myId != null
            ? DatabaseService.instance
                  .fetchFollowStats(myId)
                  .then<({int followers, int following})?>((v) => v)
                  .catchError((error) {
                    debugPrint(
                      'Could not load my profile follow counts: $error',
                    );
                    return null;
                  })
            : Future<({int followers, int following})?>.value(null),
        DatabaseService.instance.fetchMyPosts(),
        DatabaseService.instance.fetchSavedPostsPreview(),
        SharedPreferences.getInstance(),
        myId != null
            ? DatabaseService.instance.fetchProfileHighlights(myId)
            : Future<List<Map<String, dynamic>>>.value(const []),
        DatabaseService.instance.isAdultAccount(),
      ]);

      final liveComplete = ProfileService.instance.cachedProfile;
      final legacy = results[1] as Map<String, dynamic>?;
      final followStats = results[2] as ({int followers, int following})?;
      final myPosts = results[3] as List<Map<String, dynamic>>;
      final savedPosts = results[4] as List<Map<String, dynamic>>;
      final prefs = results[5] as SharedPreferences;
      final highlights = results[6] as List<Map<String, dynamic>>;
      final isAdultEligible = results[7] as bool;

      String? savedCover;
      final key = 'vyom_cover_url_${myId ?? 'guest'}';
      if (prefs.containsKey(key)) {
        savedCover = prefs.getString(key);
      }

      if (mounted) {
        final dbCover = legacy?['cover_url']?.toString() ?? '';
        final metaCover =
            AuthService.instance.currentUser?.userMetadata?['cover_url']
                ?.toString() ??
            '';
        setState(() {
          _completeProfile = liveComplete;
          _legacyProfile = legacy;
          _coverUrl =
              savedCover ??
              (dbCover.isNotEmpty
                  ? dbCover
                  : (metaCover.isNotEmpty ? metaCover : null));
          _followersCount = followStats?.followers ?? 0;
          _followingCount = followStats?.following ?? 0;
          _followersUnavailable = myId != null && followStats == null;
          _followingUnavailable = myId != null && followStats == null;
          _myPosts = myPosts;
          _savedPosts = savedPosts;
          _highlights = highlights;
          _isAdultEligible = isAdultEligible;
          _isLoading = false;
        });
        // Fire AI profile quality evaluation after profile is loaded
        _loadAiInsights(legacy);
      }
    } catch (e) {
      debugPrint('Error loading profile: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickAndUploadAvatar() async {
    try {
      if (!await AppPermissionService.instance.ensureGalleryPermission(
        context,
      )) {
        return;
      }
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      final ext = picked.path.split('.').last;
      final url = await DatabaseService.instance.uploadUserPhoto(
        bytes: bytes,
        extension: ext,
        isAvatar: true,
      );
      if (!mounted) return;
      if (url != null) await _loadAllProfileData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              url != null
                  ? 'Profile photo updated!'
                  : 'Failed to upload photo.',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('Profile photo upload failed (${e.runtimeType})');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not update profile photo. Please check your connection and try again.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _shareProfile(String displayName, String? insta) async {
    HapticFeedback.selectionClick();
    final handle = (insta != null && insta.trim().isNotEmpty)
        ? ' (@$insta)'
        : '';
    final myId = DatabaseService.instance.currentUserId;
    final profileUrl = myId != null && myId.isNotEmpty
        ? 'https://www.vyomsocial.com/profile/$myId'
        : 'https://www.vyomsocial.com';
    final summary =
        'Check out $displayName$handle on VYOM Social!\n$profileUrl';
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Profile info copied to clipboard.')),
      );
  }

  Future<void> _pickAndUploadCover() async {
    try {
      if (!await AppPermissionService.instance.ensureGalleryPermission(
        context,
      )) {
        return;
      }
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
      if (url != null && url.isNotEmpty) {
        try {
          final prefs = await SharedPreferences.getInstance();
          final uid = AuthService.instance.currentUser?.id ?? 'guest';
          await prefs.setString('vyom_cover_url_$uid', url);
        } catch (e) {
          debugPrint('Cover cache save failed (${e.runtimeType})');
        }
        if (!mounted) return;
        setState(() {
          _coverUrl = url;
          _legacyProfile = {...?_legacyProfile, 'cover_url': url};
        });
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
    } catch (e) {
      debugPrint('Cover photo upload failed (${e.runtimeType})');
      if (mounted) {
        setState(() => _isUpdatingCover = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not update cover photo. Please check your connection and try again.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _removeCover() async {
    setState(() => _isUpdatingCover = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = AuthService.instance.currentUser?.id ?? 'guest';
      await prefs.setString('vyom_cover_url_$uid', '');
    } catch (e) {
      debugPrint('Cover cache clear failed (${e.runtimeType})');
    }
    final ok = await DatabaseService.instance.removeCoverPhoto();
    if (!mounted) return;
    setState(() {
      _coverUrl = null;
      if (_legacyProfile != null) {
        _legacyProfile = {..._legacyProfile!, 'cover_url': null};
      }
      _isUpdatingCover = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Cover photo removed.' : 'Cover photo cleared.'),
      ),
    );
  }

  void _showCoverActionsSheet() {
    final hasCover = _effectiveCoverUrl.isNotEmpty;
    final textCol = ThemeController.textColor(context);
    final accentCol = ThemeController.accentColor(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: ThemeController.cardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.photo_library_outlined, color: accentCol),
              title: Text(
                hasCover ? 'Change Cover Photo' : 'Add Cover Photo',
                style: TextStyle(color: textCol),
              ),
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

  Future<void> _handleMyPostAction(
    Map<String, dynamic> item,
    String action,
  ) async {
    final rawId = item['id']?.toString() ?? '';
    final isVideo = item['isVideo'] == '1';
    if (rawId.isEmpty) return;

    if (action == 'edit') {
      final titleCtrl = TextEditingController(
        text: item['title']?.toString() ?? '',
      );
      final contentCtrl = TextEditingController(
        text: item['content']?.toString() ?? '',
      );
      late final String nextTitle;
      late final String nextContent;
      try {
        final saved = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Edit Post'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isVideo) ...[
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Title'),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: contentCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: isVideo ? 'Caption' : 'Content',
                  ),
                ),
              ],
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
        nextTitle = titleCtrl.text;
        nextContent = contentCtrl.text;
      } finally {
        titleCtrl.dispose();
        contentCtrl.dispose();
      }
      final ok = await DatabaseService.instance.updateOwnPost(
        rawId: rawId,
        isVideo: isVideo,
        title: nextTitle,
        content: nextContent,
      );
      if (mounted) {
        if (ok) _loadAllProfileData();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? 'Post updated!' : 'Could not update post'),
          ),
        );
      }
    } else if (action == 'privacy') {
      final nextPrivate = item['isPrivate'] != '1';
      final ok = await DatabaseService.instance.setOwnPostPrivacy(
        rawId: rawId,
        isVideo: isVideo,
        isPrivate: nextPrivate,
      );
      if (mounted) {
        if (ok) {
          setState(() => item['isPrivate'] = nextPrivate ? '1' : '0');
        }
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
        if (ok) {
          setState(() => _myPosts.removeWhere((p) => p['id'] == rawId));
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? 'Post deleted' : 'Could not delete post'),
          ),
        );
      }
    }
  }

  Future<void> _loadAiInsights(Map<String, dynamic>? profileData) async {
    if (!mounted) return;
    setState(() {
      _aiInsightsLoading = true;
      _aiInsightsError = null;
    });
    try {
      final result = await VyomIntelligencePrograms.instance
          .evaluateProfileQuality(profileData);
      if (mounted) {
        setState(() {
          _aiReport = result.data;
          _aiInsightsLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _aiInsightsError = 'Could not load AI insights';
          _aiInsightsLoading = false;
        });
      }
    }
  }

  Widget _buildAiInsightsSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.gutter,
        16,
        AppDimensions.gutter,
        16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome,
                size: 18,
                color: ThemeController.accentColor(context),
              ),
              const SizedBox(width: 8),
              Text(
                'AI Profile Insights',
                style: AppTextStyles.titleSm(
                  color: ThemeController.accentColor(context),
                ).copyWith(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: ThemeController.accentColor(context)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'P09',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: ThemeController.accentColor(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_aiInsightsLoading)
            _buildAiShimmer()
          else if (_aiInsightsError != null)
            Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 16,
                  color: AppColors.error,
                ),
                const SizedBox(width: 6),
                Text(
                  _aiInsightsError!,
                  style: AppTextStyles.bodySm(color: AppColors.error),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => _loadAiInsights(_legacyProfile),
                  child: const Text('Retry'),
                ),
              ],
            )
          else if (_aiReport != null)
            _buildAiReportContent(_aiReport!)
          else
            const SizedBox.shrink(),
        ],
      ),
    );
  }

  Widget _buildAiShimmer() {
    return const Row(
      children: [
        VyomSkeletonBox(
          width: 70,
          height: 70,
          borderRadius: BorderRadius.all(Radius.circular(35)),
        ),
        SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              VyomSkeletonBox(height: 14, width: double.infinity),
              SizedBox(height: 8),
              VyomSkeletonBox(height: 10, width: 160),
              SizedBox(height: 6),
              VyomSkeletonBox(height: 10, width: 120),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAiReportContent(ProfileQualityReport report) {
    final pct = report.scorePercent / 100.0;
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accentCol = ThemeController.accentColor(context);
    final surfaceLow = ThemeController.surfaceLow(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircularPercentIndicator(
              radius: 36,
              lineWidth: 5,
              percent: pct.clamp(0.0, 1.0),
              progressColor: accentCol,
              backgroundColor: surfaceLow,
              circularStrokeCap: CircularStrokeCap.round,
              center: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${report.scorePercent}%',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: accentCol,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Profile Score: ${report.scorePercent}%',
                    style: AppTextStyles.titleSm(color: textCol)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    report.scorePercent >= 80
                        ? 'Great profile! Small improvements can help.'
                        : 'Complete your profile to attract better matches.',
                    style: AppTextStyles.bodySm(color: subCol),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (report.improvements.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Suggestions to Improve',
            style: AppTextStyles.titleSm(color: textCol),
          ),
          const SizedBox(height: 6),
          ...report.improvements.map(
            (tip) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.arrow_right_rounded, size: 18, color: accentCol),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      tip,
                      style: AppTextStyles.bodySm(color: textCol),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (report.strengths.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: report.strengths
                .map(
                  (s) => Chip(
                    avatar: Icon(
                      Icons.check_circle,
                      size: 14,
                      color: context.vyomColors.success,
                    ),
                    label: Text(
                      s,
                      style: TextStyle(
                        fontSize: 11,
                        color: context.vyomColors.textPrimary,
                      ),
                    ),
                    backgroundColor: context.vyomColors.success.withValues(
                      alpha: 0.12,
                    ),
                    padding: EdgeInsets.zero,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }

  void _navigateToEdit([int initialTabIndex = 0]) async {
    await Navigator.pushNamed(
      context,
      RouteNames.editProfile,
      arguments: initialTabIndex,
    );
    _loadAllProfileData();
  }

  void _navigateToPublicPreview() {
    final complete = ProfileService.instance.cachedProfile;
    final u = complete?.userProfile;
    final uid = DatabaseService.instance.currentUserId ?? '';
    final displayName = u?.displayName?.trim().isNotEmpty == true
        ? u!.displayName!.trim()
        : (_legacyProfile?['full_name']?.toString().trim().isNotEmpty == true
              ? _legacyProfile!['full_name'].toString().trim()
              : 'VYOM Member');
    final rawUsername =
        (_legacyProfile?['username']?.toString().trim().isNotEmpty == true
            ? _legacyProfile!['username'].toString().trim()
            : _legacyProfile?['barg_username']?.toString().trim()) ??
        '';
    final cleanUsername = rawUsername.replaceFirst(RegExp(r'^@+'), '');
    final avatar =
        (_legacyProfile?['avatar_url']?.toString().trim().isNotEmpty == true)
        ? _legacyProfile!['avatar_url'].toString().trim()
        : (complete?.media.isNotEmpty == true
              ? complete!.media.first.storageReference
              : '');
    final location = [
      u?.city?.trim() ?? _legacyProfile?['location']?.toString().trim() ?? '',
      u?.country?.trim() ?? '',
    ].where((s) => s.isNotEmpty).join(', ');
    final previewModel = ProfileModel(
      id: uid,
      name: displayName,
      username: cleanUsername.isNotEmpty ? cleanUsername : null,
      age: u?.age ?? (_legacyProfile?['age'] as int?) ?? 25,
      profession:
          u?.profession ?? _legacyProfile?['profession']?.toString() ?? '',
      location: location.isNotEmpty ? location : 'India',
      imageUrl: avatar,
      compatibilityMatch: 0,
      distanceMiles: 0,
      isVerified: _legacyProfile?['is_verified'] == true,
      isOfficial: _legacyProfile?['is_official'] == true,
      isPremium: _legacyProfile?['is_premium'] == true,
      tags: complete?.interestProfile?.interests ?? const [],
      whyYouMatch: '',
      bio: u?.bio ?? _legacyProfile?['bio']?.toString() ?? '',
      zodiac: '',
      emotionalResonance: 0,
      followersCount: _followersCount,
      followingCount: _followingCount,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ProfileDetailScreen(profile: previewModel, isPublicPreview: true),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required IconData icon,
    bool isPrivate = false,
    required VoidCallback onEdit,
    required Widget child,
  }) {
    final textCol = ThemeController.textColor(context);
    final accentCol = ThemeController.accentColor(context);
    final surfaceLowCol = ThemeController.surfaceLow(context);
    final subCol = ThemeController.subtextColor(context);

    return Column(
      children: [
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: true,
            tilePadding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.gutter,
              vertical: 4,
            ),
            leading: Icon(icon, color: accentCol, size: 22),
            title: Row(
              children: [
                Flexible(
                  child: Text(
                    title,
                    style: AppTextStyles.titleSm(color: textCol),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                if (isPrivate)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: surfaceLowCol,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 10,
                          color: subCol,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          'Private',
                          style: TextStyle(
                            fontSize: 10,
                            color: subCol,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            trailing: IconButton(
              icon: Icon(Icons.edit_outlined, size: 18, color: accentCol),
              onPressed: onEdit,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.gutter,
                  0,
                  AppDimensions.gutter,
                  16,
                ),
                child: child,
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppDimensions.gutter),
          child: Divider(height: 1),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String? value) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    final subCol = ThemeController.subtextColor(context);
    final textCol = ThemeController.textColor(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: AppTextStyles.bodySm(color: subCol)),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodySm(color: textCol)
                  .copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final complete = _completeProfile;
    final user = complete?.userProfile;
    final personality = complete?.personalityProfile;
    final interest = complete?.interestProfile;
    final lifestyle = complete?.lifestyleProfile;
    final relationship = complete?.relationshipPreferences;
    final social = complete?.socialPreferences;
    final visibility = complete?.visibility;

    final String displayName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : (_legacyProfile?['full_name']?.toString().trim().isNotEmpty == true
              ? _legacyProfile!['full_name'].toString().trim()
              : 'VYOM Member');

    final rawUsername =
        (_legacyProfile?['username']?.toString().trim().isNotEmpty == true
            ? _legacyProfile!['username'].toString().trim()
            : _legacyProfile?['barg_username']?.toString().trim()) ??
        '';
    final displayUsername = rawUsername.replaceFirst(RegExp(r'^@+'), '');

    final bool showAge = visibility?.ageVisible ?? true;
    final int? displayAge = user?.age ?? (_legacyProfile?['age'] as int?);
    final String ageSuffix = showAge && displayAge != null
        ? ', $displayAge'
        : '';

    final String displayProfession =
        user?.profession ??
        _legacyProfile?['profession']?.toString() ??
        'Profession not set';

    final String displayLocation =
        user?.city ??
        _legacyProfile?['location']?.toString() ??
        'Location not set';
    final locationLabel = [
      displayLocation == 'Location not set' ? '' : displayLocation.trim(),
      user?.country?.trim() ?? '',
    ].where((part) => part.isNotEmpty).join(', ');

    final String headline = user?.headline?.trim() ?? '';

    final String bio = (user?.bio?.trim().isNotEmpty == true)
        ? user!.bio!
        : (user?.shortBio?.trim().isNotEmpty == true)
        ? user!.shortBio!
        : (_legacyProfile?['bio']?.toString().trim().isNotEmpty == true)
        ? _legacyProfile!['bio'].toString().trim()
        : '';

    final double completionScore = ProfileCompletionEngine.calculate(complete);
    final recommendations = ProfileCompletionEngine.getRecommendations(
      complete,
    );

    // Primary portrait resolution (supports user_profiles media + Supabase profiles.avatar_url/avatar_urls)
    String? primaryPhotoPath;
    if (complete != null && complete.media.isNotEmpty) {
      final p = complete.media.firstWhere(
        (m) => m.isPrimary,
        orElse: () => complete.media.first,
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
    final accentCol = ThemeController.accentColor(context);

    final bool isOfficial = _legacyProfile?['is_official'] == true;
    final bool isPremium = _legacyProfile?['is_premium'] == true;
    final bool hasGold = isOfficial || isPremium;
    final bool isVerified = _legacyProfile?['is_verified'] == true;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomAppBar(
        title: 'My Profile',
        showBack: true,
        onFilterTap: () => Navigator.pushNamed(context, RouteNames.settings),
        onAvatarTap: () => Navigator.pushNamed(context, RouteNames.settings),
      ),
      body: _isLoading
          ? const VyomProfileSkeleton()
          : RefreshIndicator(
              onRefresh: _loadAllProfileData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  children: [
                    // Full-bleed profile cover and details
                    SizedBox(
                      width: double.infinity,
                      child: Column(
                        children: [
                          // Cover Photo Banner
                          GestureDetector(
                            onTap: _isUpdatingCover
                                ? null
                                : _showCoverActionsSheet,
                            child: Stack(
                              children: [
                                SizedBox(
                                  height: 130,
                                  width: double.infinity,
                                  child:
                                      VyomNetworkImage.isNetworkReference(
                                        _effectiveCoverUrl,
                                      )
                                      ? VyomNetworkImage(
                                          imageUrl: _effectiveCoverUrl,
                                          width: double.infinity,
                                          height: 130,
                                          fit: BoxFit.cover,
                                          memCacheWidth: 900,
                                        )
                                      : (_effectiveCoverUrl.isNotEmpty &&
                                            !kIsWeb &&
                                            File(_effectiveCoverUrl)
                                                .existsSync())
                                      ? Image.file(
                                          File(_effectiveCoverUrl),
                                          width: double.infinity,
                                          height: 130,
                                          fit: BoxFit.cover,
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
                                  right: 10,
                                  bottom: 10,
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
                                        color: Colors.black.withValues(
                                          alpha: 0.6,
                                        ),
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
                                            _effectiveCoverUrl.isNotEmpty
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
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Column(
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Avatar with Circular Percent Indicator (Tap to change photo)
                                    GestureDetector(
                                      onTap: _pickAndUploadAvatar,
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          CircularPercentIndicator(
                                            radius: 42.0,
                                            lineWidth: 4.0,
                                            percent: completionScore,
                                            progressColor: hasGold
                                                ? VyomOfficialTheme.goldPrimary
                                                : accentCol,
                                            backgroundColor:
                                                ThemeController.surfaceLow(
                                                  context,
                                                ),
                                            circularStrokeCap:
                                                CircularStrokeCap.round,
                                            center: ClipOval(
                                              child:
                                                  primaryPhotoPath != null &&
                                                      VyomNetworkImage.isNetworkReference(
                                                        primaryPhotoPath,
                                                      )
                                                  ? VyomNetworkImage(
                                                      imageUrl:
                                                          primaryPhotoPath,
                                                      width: 72,
                                                      height: 72,
                                                      fit: BoxFit.cover,
                                                      memCacheWidth: 200,
                                                    )
                                                  : primaryPhotoPath != null &&
                                                        primaryPhotoPath
                                                            .startsWith(
                                                              'assets/',
                                                            )
                                                  ? Image.asset(
                                                      primaryPhotoPath,
                                                      width: 72,
                                                      height: 72,
                                                      fit: BoxFit.cover,
                                                    )
                                                  : (primaryPhotoPath != null &&
                                                        !kIsWeb &&
                                                        File(primaryPhotoPath)
                                                            .existsSync())
                                                  ? Image.file(
                                                      File(primaryPhotoPath),
                                                      width: 72,
                                                      height: 72,
                                                      fit: BoxFit.cover,
                                                    )
                                                  : VyomNetworkImage(
                                                      imageUrl: AssetConstants
                                                          .mayaPortrait,
                                                      width: 72,
                                                      height: 72,
                                                      fit: BoxFit.cover,
                                                      memCacheWidth: 200,
                                                    ),
                                            ),
                                          ),
                                          Positioned(
                                            right: 0,
                                            bottom: 0,
                                            child: Container(
                                              padding: const EdgeInsets.all(5),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: cardCol,
                                                  width: 2,
                                                ),
                                              ),
                                              child: const Icon(
                                                Icons.camera_alt_rounded,
                                                size: 12,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 14),

                                    // Identity & Vocation
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  '$displayName$ageSuffix',
                                                  style:
                                                      AppTextStyles.titleSm(
                                                        color: textCol,
                                                      ).copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (isVerified) ...[
                                                const SizedBox(width: 6),
                                                VyomVerificationBadge(
                                                  isVerified: isVerified,
                                                  isOfficial: isOfficial,
                                                  isPremium: isPremium,
                                                  size: 18,
                                                  showOfficialLabel: hasGold,
                                                ),
                                              ],
                                            ],
                                          ),
                                          if (displayUsername.isNotEmpty) ...[
                                            const SizedBox(height: 1),
                                            VyomUsernamePill(
                                              username: displayUsername,
                                              accentColor: accentCol,
                                            ),
                                          ],
                                          const SizedBox(height: 2),
                                          Text(
                                            '$displayProfession • $displayLocation',
                                            style: AppTextStyles.bodySm(
                                              color: subCol,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            headline,
                                            style:
                                                AppTextStyles.bodySm(
                                                  color: accentCol,
                                                ).copyWith(
                                                  fontWeight: FontWeight.w500,
                                                ),
                                            maxLines: 2,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),

                                // Followers & Following Stats Row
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
                                            ).then(
                                              (_) => _loadAllProfileData(),
                                            );
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          child: Column(
                                            children: [
                                              Text(
                                                _followersUnavailable
                                                    ? '—'
                                                    : formatCompactCount(
                                                        _followersCount,
                                                      ),
                                                style:
                                                    AppTextStyles.titleSm(
                                                      color: textCol,
                                                    ).copyWith(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                              Text(
                                                'Followers',
                                                style: AppTextStyles.labelSm(
                                                  color: subCol,
                                                ),
                                              ),
                                            ],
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
                                            ).then(
                                              (_) => _loadAllProfileData(),
                                            );
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          child: Column(
                                            children: [
                                              Text(
                                                _followingUnavailable
                                                    ? '—'
                                                    : formatCompactCount(
                                                        _followingCount,
                                                      ),
                                                style:
                                                    AppTextStyles.titleSm(
                                                      color: textCol,
                                                    ).copyWith(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                              Text(
                                                'Following',
                                                style: AppTextStyles.labelSm(
                                                  color: subCol,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),

                                // Profile Completion Card (Owner-only)
                                Container(
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: accentCol.withValues(alpha: 0.06),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: accentCol.withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.auto_awesome_rounded,
                                            color: accentCol,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'Profile Completion • ${(completionScore * 100).round()}% Complete',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                                color: textCol,
                                              ),
                                            ),
                                          ),
                                          TextButton(
                                            style: TextButton.styleFrom(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                  ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            onPressed: () => _navigateToEdit(0),
                                            child: Text(
                                              completionScore >= 1.0
                                                  ? 'Edit'
                                                  : 'Continue',
                                              style: TextStyle(
                                                color: accentCol,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        child: LinearProgressIndicator(
                                          value: completionScore,
                                          minHeight: 6,
                                          backgroundColor: accentCol.withValues(
                                            alpha: 0.14,
                                          ),
                                          valueColor: AlwaysStoppedAnimation(
                                            accentCol,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        ProfileCompletionEngine.milestoneMessage(
                                          completionScore,
                                        ),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: subCol,
                                        ),
                                      ),
                                      if (ProfileCompletionEngine.remainingSections(
                                        complete,
                                      ).isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          'Next: ${ProfileCompletionEngine.remainingSections(complete).take(3).join(' • ')}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: accentCol,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Action Buttons Bar
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.icon(
                                        onPressed: () => _navigateToEdit(0),
                                        icon: const Icon(
                                          Icons.edit_note_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Edit Profile'),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: AppColors.primary,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _navigateToPublicPreview,
                                        icon: const Icon(
                                          Icons.visibility_outlined,
                                          size: 18,
                                        ),
                                        label: const Text('Public View'),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: accentCol,
                                          side: BorderSide(color: accentCol),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton.outlined(
                                      onPressed: () => _shareProfile(
                                        displayName,
                                        user?.instagramId ??
                                            _legacyProfile?['instagram_id']
                                                ?.toString(),
                                      ),
                                      icon: Icon(
                                        Icons.share_outlined,
                                        size: 18,
                                        color: accentCol,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: BorderSide(color: accentCol),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      tooltip: 'Share Profile',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // AI Profile Insights Card (P09)
                    _buildAiInsightsSection(),

                    // Recommendations Callout if any
                    if (recommendations.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppDimensions.gutter,
                          0,
                          AppDimensions.gutter,
                          16,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.lightbulb_outline_rounded,
                              color: accentCol,
                              size: 22,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    recommendations.first.title,
                                    style: AppTextStyles.titleSm(
                                      color: textCol,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    recommendations.first.description,
                                    style: AppTextStyles.bodySm(color: subCol),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () => _navigateToEdit(0),
                              child: Text(
                                'Add',
                                style: TextStyle(
                                  color: accentCol,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // SECTION 1: ABOUT ME
                    _buildSection(
                      title: 'About Me',
                      icon: Icons.notes_rounded,
                      onEdit: () => _navigateToEdit(1),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bio,
                            style: AppTextStyles.bodyMd(color: textCol),
                          ),
                          if (user?.thingsIEnjoy != null &&
                              user!.thingsIEnjoy!.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Things I Enjoy',
                              style: AppTextStyles.titleSm(color: accentCol),
                            ),
                            Text(
                              user.thingsIEnjoy!,
                              style: AppTextStyles.bodySm(color: subCol),
                            ),
                          ],
                          if (user?.idealWeekend != null &&
                              user!.idealWeekend!.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Ideal Weekend',
                              style: AppTextStyles.titleSm(color: accentCol),
                            ),
                            Text(
                              user.idealWeekend!,
                              style: AppTextStyles.bodySm(color: subCol),
                            ),
                          ],
                        ],
                      ),
                    ),

                    if (_highlights.isNotEmpty || _myPosts.isNotEmpty)
                      _buildOwnHighlightsSection(textCol, accentCol),

                    // SECTION 2: BASIC INFORMATION
                    _buildSection(
                      title: 'Basic Information',
                      icon: Icons.badge_outlined,
                      onEdit: () => _navigateToEdit(0),
                      child: Column(
                        children: [
                          _buildInfoRow(
                            'Gender',
                            user?.gender ?? 'Not specified',
                          ),
                          if ((user?.instagramId ??
                                      _legacyProfile?['instagram_id']
                                          ?.toString())
                                  ?.trim()
                                  .isNotEmpty ==
                              true)
                            _buildInfoRow(
                              'Instagram',
                              '@${(user?.instagramId ?? _legacyProfile?['instagram_id']?.toString())!.trim().replaceFirst(RegExp(r'^@+'), '')}',
                            ),
                          if (user?.pronouns != null)
                            _buildInfoRow('Pronouns', user!.pronouns),
                          _buildInfoRow(
                            'Location',
                            locationLabel.isEmpty
                                ? 'Location not set'
                                : locationLabel,
                          ),
                          if (user?.hometown != null)
                            _buildInfoRow('Hometown', user!.hometown),
                          _buildInfoRow(
                            'Work Mode',
                            user?.workMode ?? 'Not specified',
                          ),
                        ],
                      ),
                    ),

                    // SECTION 3: PERSONALITY
                    _buildSection(
                      title: 'Personality & Resonance',
                      icon: Icons.psychology_outlined,
                      onEdit: () => _navigateToEdit(2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryFixed,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  personality?.energyType ?? 'Ambivert',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (personality?.communicationStyle != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ThemeController.isDark(context)
                                        ? const Color(0xFF2B2435)
                                        : AppColors.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    personality!.communicationStyle!,
                                    style: TextStyle(
                                      color: ThemeController.textColor(context),
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (personality?.personalValues.isNotEmpty ==
                              true) ...[
                            Text(
                              'Core Values',
                              style: AppTextStyles.titleSm(
                                color: ThemeController.textColor(context),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: personality!.personalValues
                                  .map(
                                    (v) => Chip(
                                      label: Text(
                                        v,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(
                                    Icons.quiz_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Chemistry Quiz'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primary,
                                    side: const BorderSide(
                                      color: AppColors.primary,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () => Navigator.pushNamed(
                                    context,
                                    RouteNames.chemistryQuiz,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(Icons.psychology, size: 16),
                                  label: const Text('Assessment'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primary,
                                    side: const BorderSide(
                                      color: AppColors.primary,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () => Navigator.pushNamed(
                                    context,
                                    RouteNames.personalityIntro,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // SECTION 4: INTERESTS & HOBBIES
                    _buildSection(
                      title: 'Passions & Interests',
                      icon: Icons.interests_outlined,
                      onEdit: () => _navigateToEdit(3),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children:
                            (interest?.interests.isNotEmpty == true
                                    ? interest!.interests
                                    : [
                                        'Acoustic Jazz',
                                        'Contemporary Art',
                                        'Mid-Century Design',
                                        'Urban Cycling',
                                      ])
                                .map((item) {
                                  final isFav =
                                      interest?.favouriteInterests.contains(
                                        item,
                                      ) ??
                                      false;
                                  return Chip(
                                    avatar: isFav
                                        ? const Icon(
                                            Icons.star_rounded,
                                            size: 16,
                                            color: Colors.amber,
                                          )
                                        : null,
                                    backgroundColor: isFav
                                        ? AppColors.primaryFixed
                                        : AppColors.surfaceContainerHigh,
                                    label: Text(
                                      item,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  );
                                })
                                .toList(),
                      ),
                    ),

                    // SECTION 5: LIFESTYLE
                    if (lifestyle != null)
                      _buildSection(
                        title: 'Lifestyle Cadence',
                        icon: Icons.nightlife_rounded,
                        onEdit: () => _navigateToEdit(4),
                        child: Column(
                          children: [
                            if (lifestyle.routineType != null)
                              _buildInfoRow('Routine', lifestyle.routineType),
                            if (lifestyle.fitnessFrequency != null)
                              _buildInfoRow(
                                'Fitness',
                                lifestyle.fitnessFrequency,
                              ),
                            if (lifestyle.foodPreferences.isNotEmpty)
                              _buildInfoRow(
                                'Diet',
                                lifestyle.foodPreferences.join(', '),
                              ),
                            if (lifestyle.petPreference != null)
                              _buildInfoRow('Pets', lifestyle.petPreference),
                            if (lifestyle.travelFrequency != null)
                              _buildInfoRow(
                                'Travel',
                                lifestyle.travelFrequency,
                              ),
                            if (lifestyle.workLifeBalance != null)
                              _buildInfoRow(
                                'Work-Life',
                                lifestyle.workLifeBalance,
                              ),
                          ],
                        ),
                      ),

                    if (_isAdultEligible)
                      _buildSection(
                        title: 'Dating Preferences',
                        icon: Icons.favorite_border_rounded,
                        isPrivate: true,
                        onEdit: () => _navigateToEdit(5),
                        child: Column(
                          children: [
                            _buildInfoRow(
                              'Looking for',
                              relationship?.relationshipIntention ??
                                  'Long-term Relationship',
                            ),
                            _buildInfoRow(
                              'Age Range',
                              '${relationship?.preferredAgeMin ?? 21} – ${relationship?.preferredAgeMax ?? 35} yrs',
                            ),
                            _buildInfoRow(
                              'Max Distance',
                              '${relationship?.preferredDistanceKm ?? 50} km',
                            ),
                            if (relationship?.relationshipPace != null)
                              _buildInfoRow(
                                'Pace',
                                relationship!.relationshipPace,
                              ),
                            if (relationship?.idealFirstDate != null)
                              _buildInfoRow(
                                'Ideal Date',
                                relationship!.idealFirstDate,
                              ),
                          ],
                        ),
                      ),

                    // SECTION 7: SOCIAL DISCOVERY MODES
                    if (social != null)
                      _buildSection(
                        title: 'Discovery Modes',
                        icon: Icons.hub_outlined,
                        onEdit: () => _navigateToEdit(6),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (social.friendshipEnabled)
                              const Chip(label: Text('🤝 Friendship')),
                            if (_isAdultEligible && social.datingEnabled)
                              const Chip(label: Text('💑 Dating')),
                            if (social.travelCompanionEnabled)
                              const Chip(label: Text('✈️ Travel')),
                            if (social.activityPartnerEnabled)
                              const Chip(label: Text('🎯 Activities')),
                            if (social.creativeCollabEnabled)
                              const Chip(label: Text('🎨 Creative')),
                            if (social.networkingEnabled)
                              const Chip(label: Text('💼 Networking')),
                          ],
                        ),
                      ),

                    // SECTION 8: PHOTOS & MEDIA
                    if (complete != null && complete.media.isNotEmpty)
                      _buildSection(
                        title: 'Gallery Media',
                        icon: Icons.photo_library_outlined,
                        onEdit: () => _navigateToEdit(7),
                        child: SizedBox(
                          height: 110,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: complete.media.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 10),
                            itemBuilder: (ctx, i) {
                              final m = complete.media[i];
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child:
                                    VyomNetworkImage.isNetworkReference(
                                      m.storageReference,
                                    )
                                    ? VyomNetworkImage(
                                        imageUrl: m.storageReference,
                                        width: 85,
                                        height: 110,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 240,
                                      )
                                    : m.storageReference.startsWith('assets/')
                                    ? Image.asset(
                                        m.storageReference,
                                        width: 85,
                                        height: 110,
                                        fit: BoxFit.cover,
                                      )
                                    : (!kIsWeb &&
                                          File(m.storageReference).existsSync())
                                    ? Image.file(
                                        File(m.storageReference),
                                        width: 85,
                                        height: 110,
                                        fit: BoxFit.cover,
                                      )
                                    : VyomNetworkImage(
                                        imageUrl: AssetConstants.mayaPortrait,
                                        width: 85,
                                        height: 110,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 240,
                                      ),
                              );
                            },
                          ),
                        ),
                      ),

                    // MY POSTS & REELS
                    if (_myPosts.isNotEmpty)
                      _buildSection(
                        title: 'My Posts & Reels (${_myPosts.length})',
                        icon: Icons.grid_on_rounded,
                        onEdit: () =>
                            Navigator.pushNamed(context, RouteNames.createPost),
                        child: SizedBox(
                          height: 118,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _myPosts.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 10),
                            itemBuilder: (ctx, i) {
                              final item = _myPosts[i];
                              final img =
                                  item['image']?.toString().trim() ?? '';
                              final videoUrl =
                                  item['videoUrl']?.toString().trim() ?? '';
                              final isVideo = item['isVideo'] == '1';
                              final hasMedia = img.isNotEmpty || isVideo;
                              final createdAt =
                                  item['createdAt']?.toString() ?? '';
                              final relTime =
                                  PostTimestampFormatter.formatRelative(
                                    createdAt,
                                  );
                              final textBody =
                                  (item['content']
                                          ?.toString()
                                          .trim()
                                          .isNotEmpty ==
                                      true)
                                  ? item['content'].toString().trim()
                                  : (item['title']?.toString().trim() ??
                                        'Post');
                              return GestureDetector(
                                onTap: () => Navigator.pushNamed(
                                  context,
                                  RouteNames.profileMediaDetail,
                                  arguments: ProfileMediaItem(
                                    id: item['id']?.toString() ?? '',
                                    ownerId:
                                        DatabaseService
                                            .instance
                                            .currentUserId ??
                                        '',
                                    ownerName:
                                        _completeProfile
                                            ?.userProfile
                                            ?.displayName ??
                                        _legacyProfile?['full_name']
                                            ?.toString() ??
                                        'My Profile',
                                    caption: textBody,
                                    imageUrl: isVideo ? '' : img,
                                    videoUrl: isVideo
                                        ? (videoUrl.isNotEmpty ? videoUrl : img)
                                        : '',
                                    thumbnailUrl: isVideo ? img : '',
                                    createdAt: createdAt,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Stack(
                                    children: [
                                      if (hasMedia)
                                        VyomNetworkImage(
                                          imageUrl: img,
                                          width: 96,
                                          height: 118,
                                          fit: BoxFit.cover,
                                          memCacheWidth: 220,
                                        )
                                      else
                                        Container(
                                          width: 168,
                                          height: 118,
                                          padding: const EdgeInsets.fromLTRB(
                                            10,
                                            10,
                                            26,
                                            10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: ThemeController.cardColor(
                                              context,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color:
                                                  ThemeController.borderColor(
                                                    context,
                                                  ),
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  textBody,
                                                  maxLines: 4,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    height: 1.35,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        ThemeController.textColor(
                                                          context,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                              if (relTime.isNotEmpty) ...[
                                                const SizedBox(height: 4),
                                                Text(
                                                  relTime,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color:
                                                        ThemeController.subtextColor(
                                                          context,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      if (hasMedia && relTime.isNotEmpty)
                                        Positioned(
                                          bottom: 6,
                                          right: 6,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: 0.65,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              relTime,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (isVideo)
                                        const Positioned(
                                          top: 6,
                                          left: 6,
                                          child: Icon(
                                            Icons.play_circle_filled,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                        ),
                                      if (item['isPrivate'] == '1')
                                        Positioned(
                                          bottom: 6,
                                          left: 6,
                                          child: Container(
                                            padding: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: 0.65,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.lock_rounded,
                                              color: Colors.white,
                                              size: 12,
                                            ),
                                          ),
                                        ),
                                      Positioned(
                                        top: 2,
                                        right: 2,
                                        child: PopupMenuButton<String>(
                                          padding: EdgeInsets.zero,
                                          icon: Container(
                                            padding: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: 0.55,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.more_horiz,
                                              color: Colors.white,
                                              size: 14,
                                            ),
                                          ),
                                          onSelected: (action) =>
                                              _handleMyPostAction(item, action),
                                          itemBuilder: (_) {
                                            final isPriv =
                                                item['isPrivate'] == '1';
                                            return [
                                              const PopupMenuItem(
                                                value: 'edit',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.edit_outlined,
                                                      size: 17,
                                                    ),
                                                    SizedBox(width: 8),
                                                    Text('Edit Post'),
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem(
                                                value: 'privacy',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      isPriv
                                                          ? Icons.public_rounded
                                                          : Icons
                                                                .lock_outline_rounded,
                                                      size: 17,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      isPriv
                                                          ? 'Make Public'
                                                          : 'Make Private',
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const PopupMenuItem(
                                                value: 'delete',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.delete_outline,
                                                      size: 17,
                                                      color: AppColors.error,
                                                    ),
                                                    SizedBox(width: 8),
                                                    Text(
                                                      'Delete',
                                                      style: TextStyle(
                                                        color: AppColors.error,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ];
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),

                    // SAVED POSTS
                    if (_savedPosts.isNotEmpty)
                      _buildSection(
                        title: 'Saved Posts (${_savedPosts.length})',
                        icon: Icons.bookmark_outline_rounded,
                        onEdit: () =>
                            Navigator.pushNamed(context, RouteNames.explore),
                        child: SizedBox(
                          height: 110,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _savedPosts.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 10),
                            itemBuilder: (ctx, i) {
                              final item = _savedPosts[i];
                              final img = item['image']?.toString() ?? '';
                              final isVideo = item['isVideo'] == '1';
                              return GestureDetector(
                                onTap: () => Navigator.pushNamed(
                                  context,
                                  isVideo
                                      ? RouteNames.vibe
                                      : RouteNames.explore,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Stack(
                                    children: [
                                      if (img.isNotEmpty)
                                        VyomNetworkImage(
                                          imageUrl: img,
                                          width: 90,
                                          height: 110,
                                          fit: BoxFit.cover,
                                          memCacheWidth: 220,
                                        )
                                      else
                                        Container(
                                          width: 90,
                                          height: 110,
                                          color: AppColors.softRose,
                                          padding: const EdgeInsets.all(8),
                                          child: Center(
                                            child: Text(
                                              item['title']?.toString() ??
                                                  'Saved',
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (isVideo)
                                        const Positioned(
                                          top: 6,
                                          left: 6,
                                          child: Icon(
                                            Icons.play_circle_filled,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                        ),
                                      if (item['isPrivate'] == '1')
                                        Positioned(
                                          bottom: 6,
                                          left: 6,
                                          child: Container(
                                            padding: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: 0.65,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.lock_rounded,
                                              color: Colors.white,
                                              size: 12,
                                            ),
                                          ),
                                        ),
                                      Positioned(
                                        top: 2,
                                        right: 2,
                                        child: PopupMenuButton<String>(
                                          padding: EdgeInsets.zero,
                                          icon: Container(
                                            padding: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: 0.55,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.more_horiz,
                                              color: Colors.white,
                                              size: 14,
                                            ),
                                          ),
                                          onSelected: (action) =>
                                              _handleMyPostAction(item, action),
                                          itemBuilder: (_) {
                                            final isPriv =
                                                item['isPrivate'] == '1';
                                            return [
                                              const PopupMenuItem(
                                                value: 'edit',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.edit_outlined,
                                                      size: 17,
                                                    ),
                                                    SizedBox(width: 8),
                                                    Text('Edit Post'),
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem(
                                                value: 'privacy',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      isPriv
                                                          ? Icons.public_rounded
                                                          : Icons
                                                                .lock_outline_rounded,
                                                      size: 17,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      isPriv
                                                          ? 'Make Public'
                                                          : 'Make Private',
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const PopupMenuItem(
                                                value: 'delete',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.delete_outline,
                                                      size: 17,
                                                      color: AppColors.error,
                                                    ),
                                                    SizedBox(width: 8),
                                                    Text(
                                                      'Delete',
                                                      style: TextStyle(
                                                        color: AppColors.error,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ];
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),

                    // SECTION 9: PROFILE PROMPTS
                    if (complete != null && complete.prompts.isNotEmpty)
                      _buildSection(
                        title: 'Profile Prompts',
                        icon: Icons.chat_bubble_outline_rounded,
                        onEdit: () => _navigateToEdit(8),
                        child: Column(
                          children: complete.prompts.map((pr) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pr.promptText,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: ThemeController.accentColor(
                                        context,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    pr.answer,
                                    style: AppTextStyles.bodyMd(
                                      color: ThemeController.textColor(context),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),

                    // SECTION 10: EDUCATION & CAREER
                    _buildSection(
                      title: 'Education & Career',
                      icon: Icons.school_outlined,
                      onEdit: () => _navigateToEdit(0),
                      child: Column(
                        children: [
                          _buildInfoRow('Profession', displayProfession),
                          if (user?.education != null)
                            _buildInfoRow('Education', user!.education),
                          if (user?.industry != null)
                            _buildInfoRow('Industry', user!.industry),
                          if (user?.jobTitle != null)
                            _buildInfoRow('Job Title', user!.jobTitle),
                        ],
                      ),
                    ),

                    // SECTION 11: LANGUAGES
                    if (user?.languages.isNotEmpty == true)
                      _buildSection(
                        title: 'Languages Spoken',
                        icon: Icons.translate_rounded,
                        onEdit: () => _navigateToEdit(0),
                        child: Wrap(
                          spacing: 8,
                          children: user!.languages
                              .map((l) => Chip(label: Text(l)))
                              .toList(),
                        ),
                      ),

                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildOwnHighlightsSection(Color textCol, Color accentCol) {
    return _buildSection(
      title: 'Highlights',
      icon: Icons.auto_awesome_outlined,
      onEdit: _openAddHighlightSheet,
      child: SizedBox(
        height: 84,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            GestureDetector(
              onTap: _openAddHighlightSheet,
              child: SizedBox(
                width: 64,
                child: Column(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: accentCol, width: 1.5),
                      ),
                      child: Icon(Icons.add_rounded, color: accentCol),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Add',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: textCol,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            for (final h in _highlights) ...[
              GestureDetector(
                onLongPress: () async {
                  final id = h['id']?.toString() ?? '';
                  if (id.isEmpty) return;
                  final ok = await DatabaseService.instance
                      .deleteProfileHighlight(id);
                  if (ok && mounted) _loadAllProfileData();
                },
                child: SizedBox(
                  width: 64,
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: accentCol, width: 1.5),
                        ),
                        child: ClipOval(
                          child: VyomNetworkImage(
                            imageUrl: h['media_url']?.toString() ?? '',
                            fit: BoxFit.cover,
                            memCacheWidth: 160,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        h['title']?.toString() ?? 'Highlight',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: textCol,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openAddHighlightSheet() async {
    final mediaPosts = _myPosts
        .where((p) => (p['image']?.toString().trim().isNotEmpty == true))
        .toList();
    if (mediaPosts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Publish a post with a photo first to add a Highlight.',
          ),
        ),
      );
      return;
    }
    String selectedCategory = 'Lifestyle';
    final titleCtrl = TextEditingController();
    Map<String, dynamic> selectedPost = mediaPosts.first;

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add Profile Highlight',
                style: AppTextStyles.titleSm(color: AppColors.onSurface),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                maxLength: 30,
                decoration: const InputDecoration(
                  labelText: 'Highlight Title',
                  hintText: 'e.g. Travel, Creative, Memories',
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: ['Travel', 'Lifestyle', 'Creative', 'Memories']
                    .map(
                      (cat) => ChoiceChip(
                        label: Text(cat),
                        selected: selectedCategory == cat,
                        onSelected: (_) =>
                            setModalState(() => selectedCategory = cat),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 70,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: mediaPosts.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final post = mediaPosts[idx];
                    final isSelected = post['id'] == selectedPost['id'];
                    return GestureDetector(
                      onTap: () => setModalState(() => selectedPost = post),
                      child: Container(
                        width: 70,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: VyomNetworkImage(
                          imageUrl: post['image']?.toString() ?? '',
                          fit: BoxFit.cover,
                          memCacheWidth: 160,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  final title = titleCtrl.text.trim().isEmpty
                      ? selectedCategory
                      : titleCtrl.text.trim();
                  final ok = await DatabaseService.instance
                      .createProfileHighlight(
                        category: selectedCategory,
                        title: title,
                        mediaUrl: selectedPost['image']?.toString() ?? '',
                        sourcePostId: selectedPost['id']?.toString(),
                      );
                  if (ctx.mounted) Navigator.pop(ctx, ok);
                },
                child: const Text('Save Highlight'),
              ),
            ],
          ),
        ),
      ),
    );
    titleCtrl.dispose();
    if (created == true && mounted) {
      _loadAllProfileData();
    }
  }
}
