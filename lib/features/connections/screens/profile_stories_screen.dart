import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/app_permission_service.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/storage_media_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/images/vyom_network_image.dart';

/// Fullscreen Profile Stories Experience
/// Displays live Supabase BARG & signup user stories with reply and like persistence.
class ProfileStoriesScreen extends StatefulWidget {
  final String? authorName;
  final String? authorImage;

  const ProfileStoriesScreen({super.key, this.authorName, this.authorImage});

  @override
  State<ProfileStoriesScreen> createState() => _ProfileStoriesScreenState();
}

class _ProfileStoriesScreenState extends State<ProfileStoriesScreen> {
  int _activeStoryIndex = 0;
  bool _isLoading = true;
  bool _isUploadingStory = false;
  final TextEditingController _replyController = TextEditingController();
  final List<Map<String, String>> _stories = [];

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.userControlsChanges.addListener(
      _onUserControlsChanged,
    );
    _loadLiveStories();
  }

  void _onUserControlsChanged() {
    if (mounted) _loadLiveStories();
  }

  Future<void> _loadLiveStories() async {
    try {
      final client = Supabase.instance.client;
      final currentUserId = client.auth.currentUser?.id;
      final results = await Future.wait([
        client
            .from('stories')
            .select(
              'id, user_id, media_url, caption, created_at, expires_at, profiles(first_name, avatar_url)',
            )
            .gt('expires_at', DateTime.now().toUtc().toIso8601String())
            .order('created_at', ascending: false)
            .limit(20)
            .then<List<dynamic>>((value) => value as List<dynamic>)
            .catchError((_) => <dynamic>[]),
        DatabaseService.instance.fetchCommunityPosts(),
        DatabaseService.instance.fetchBargPosts(limit: 15),
        DatabaseService.instance.fetchBargProfiles(limit: 50),
        DatabaseService.instance.fetchBlockedAndMutedIds(),
      ]);
      final userStories = results[0] as List<dynamic>;
      final community = results[1] as List<Map<String, dynamic>>;
      final barg = results[2] as List<Map<String, dynamic>>;
      final bargProfiles = results[3] as List<Map<String, dynamic>>;
      final hiddenUserIds = results[4] as Set<String>;
      final bargByUsername = <String, Map<String, dynamic>>{};
      for (final profile in bargProfiles) {
        final username = (profile['barg_username']?.toString().trim() ?? '')
            .replaceFirst(RegExp(r'^@'), '')
            .toLowerCase();
        if (username.isNotEmpty) bargByUsername[username] = profile;
      }

      final List<Map<String, String>> loaded = [];

      for (final row in userStories) {
        if (row is! Map) continue;
        final media = row['media_url']?.toString().trim() ?? '';
        if (media.isEmpty) continue;
        final profile = row['profiles'] is Map
            ? Map<String, dynamic>.from(row['profiles'] as Map)
            : const <String, dynamic>{};
        final ownerId = row['user_id']?.toString() ?? '';
        if (ownerId != currentUserId && hiddenUserIds.contains(ownerId)) {
          continue;
        }
        loaded.add({
          'id': 'story_${row['id']}',
          'storyRowId': row['id']?.toString() ?? '',
          'userId': ownerId,
          'isOwn': (currentUserId != null && ownerId == currentUserId)
              .toString(),
          'author': profile['first_name']?.toString().trim().isNotEmpty == true
              ? profile['first_name'].toString().trim()
              : 'VYOM Member',
          'avatar': profile['avatar_url']?.toString() ?? '',
          'image': media,
          'caption': row['caption']?.toString().isNotEmpty == true
              ? row['caption'].toString()
              : 'Shared a 24h story',
          'time': '24h Story',
        });
      }

      for (final c in community) {
        final ownerId = c['user_id']?.toString() ?? '';
        if (hiddenUserIds.contains(ownerId)) continue;
        final media = c['media_url']?.toString().trim() ?? '';
        if (media.isEmpty) continue;
        loaded.add({
          'id': 'comm_${c['id']}',
          'author': c['author_name']?.toString() ?? 'VYOM Member',
          'avatar': c['author_avatar']?.toString() ?? '',
          'image': media,
          'caption': (c['title']?.toString().isNotEmpty == true)
              ? c['title'].toString()
              : (c['content']?.toString() ?? 'Shared a story'),
          'time': 'Live',
        });
      }

      for (final b in barg) {
        final media = DatabaseService.extractBargMedia(b);
        final img = media.imageUrl ?? '';
        if (img.isEmpty) continue;
        final rawUsername =
            b['barg_owner_username']?.toString().trim() ?? 'creator';
        final uname = rawUsername.startsWith('@')
            ? rawUsername.substring(1)
            : rawUsername;
        final full = b['barg_owner_full_name']?.toString().trim() ?? '';
        final profileRow = bargByUsername[uname.toLowerCase()];
        final profile = profileRow == null
            ? null
            : DatabaseService.bargProfileToModel(profileRow);
        final ownerId = b['barg_owner_id']?.toString() ?? '';
        final linkedUserId =
            profile?.id ??
            (DatabaseService.instance.isFollowableUserId(ownerId)
                ? ownerId
                : '');
        if (linkedUserId.isNotEmpty && hiddenUserIds.contains(linkedUserId)) {
          continue;
        }
        loaded.add({
          'id': 'barg_${b['barg_id']}',
          'author': profile?.name ?? (full.isNotEmpty ? full : '@$uname'),
          'avatar': profile?.imageUrl.isNotEmpty == true
              ? profile!.imageUrl
              : DatabaseService.bargProfileImageUrl(b),
          'image': img,
          'caption': b['barg_caption']?.toString() ?? 'Featured story',
          'time': 'Featured',
        });
      }

      if (mounted) {
        setState(() {
          _stories
            ..clear()
            ..addAll(loaded);
          _activeStoryIndex = 0;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    DatabaseService.instance.userControlsChanges.removeListener(
      _onUserControlsChanged,
    );
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _createStory() async {
    final myId = DatabaseService.instance.currentUserId;
    if (myId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to post a story.')),
      );
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take Story Photo'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    final hasPermission = source == ImageSource.camera
        ? await AppPermissionService.instance.ensureCameraPermission(context)
        : await AppPermissionService.instance.ensureGalleryPermission(context);
    if (!hasPermission || !mounted) return;

    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1200,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    final captionCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add Story Caption'),
        content: TextField(
          controller: captionCtrl,
          maxLength: 200,
          decoration: const InputDecoration(
            hintText: 'Optional caption for your 24h story...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Share Story'),
          ),
        ],
      ),
    );
    final caption = captionCtrl.text.trim();
    captionCtrl.dispose();
    if (confirmed != true || !mounted) return;

    if (_isUploadingStory) return;
    setState(() => _isUploadingStory = true);
    String? mediaReference;
    try {
      final bytes = await picked.readAsBytes();
      final validation = StorageMediaService.validateMedia(
        bytes: bytes,
        bucket: 'photos',
        rawPathOrExt: picked.path,
        fallbackKind: MediaKind.image,
      );
      if (!validation.isValid || validation.mimeType == null) {
        throw StateError(
          validation.errorMessage ?? 'Story image is invalid or too large.',
        );
      }
      mediaReference = await StorageMediaService.instance.uploadBinaryWithRetry(
        purpose: 'story',
        bytes: bytes,
        contentType: validation.mimeType!,
        idempotencyKey: const Uuid().v4(),
      );
      await Supabase.instance.client.from('stories').insert({
        'user_id': myId,
        'media_url': mediaReference,
        'media_type': 'image',
        'caption': caption,
      });
      if (!mounted) return;
      await _loadLiveStories();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Story shared for 24 hours.')),
      );
    } catch (e) {
      if (mediaReference != null) {
        await StorageMediaService.instance.removeObjectQuietly(
          reference: mediaReference,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not share story: $e')));
    } finally {
      if (mounted) setState(() => _isUploadingStory = false);
    }
  }

  Future<void> _deleteCurrentStory(Map<String, String> story) async {
    final rowId = story['storyRowId'] ?? '';
    if (rowId.isEmpty) return;
    try {
      final client = Supabase.instance.client;
      await client.from('stories').delete().eq('id', rowId);
      final mediaRef = story['image'] ?? '';
      await StorageMediaService.instance.removeObjectQuietly(
        reference: mediaRef,
      );
      if (!mounted) return;
      await _loadLiveStories();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Story deleted.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not delete story: $e')));
    }
  }

  void _nextStory() {
    if (_activeStoryIndex < _stories.length - 1) {
      setState(() => _activeStoryIndex++);
    } else {
      Navigator.pop(context);
    }
  }

  void _prevStory() {
    if (_activeStoryIndex > 0) {
      setState(() => _activeStoryIndex--);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (_stories.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              icon: const Icon(Icons.add_a_photo_outlined),
              tooltip: 'Add Story',
              onPressed: _isUploadingStory ? null : _createStory,
            ),
          ],
        ),
        body: const Center(
          child: Text(
            'No stories available right now',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ),
      );
    }

    final story = _stories[_activeStoryIndex];
    final authorName = widget.authorName ?? story['author'] ?? 'VYOM Member';
    final authorAvatar = widget.authorImage ?? story['avatar'] ?? '';

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Background Story Image
          Positioned.fill(
            child: GestureDetector(
              onTapUp: (details) {
                final width = MediaQuery.of(context).size.width;
                if (details.globalPosition.dx < width / 3) {
                  _prevStory();
                } else {
                  _nextStory();
                }
              },
              child: VyomNetworkImage(
                imageUrl: story['image'] ?? '',
                fit: BoxFit.cover,
                memCacheWidth: 900,
              ),
            ),
          ),

          // Gradient Overlay
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.6),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.8),
                  ],
                  stops: const [0.0, 0.4, 1.0],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),

          // Top Progress Bars & Author Row
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: List.generate(_stories.length, (idx) {
                      return Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          height: 3,
                          decoration: BoxDecoration(
                            color: idx <= _activeStoryIndex
                                ? Colors.white
                                : Colors.white30,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      ClipOval(
                        child: VyomNetworkImage(
                          imageUrl: authorAvatar,
                          width: 38,
                          height: 38,
                          fit: BoxFit.cover,
                          memCacheWidth: 120,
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
                                    authorName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.titleSm(
                                      color: Colors.white,
                                    ).copyWith(fontSize: 14),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.verified,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                              ],
                            ),
                            Text(
                              story['time'] ?? 'Live',
                              style: AppTextStyles.labelSm(
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: _isUploadingStory
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.add_a_photo_outlined,
                                color: Colors.white,
                              ),
                        tooltip: 'Add Story',
                        onPressed: _isUploadingStory ? null : _createStory,
                      ),
                      if (story['isOwn'] == 'true')
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.white,
                          ),
                          tooltip: 'Delete Story',
                          onPressed: () => _deleteCurrentStory(story),
                        ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Caption & Reply Box (Bottom)
          Positioned(
            bottom: 20,
            left: 16,
            right: 16,
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if ((story['caption'] ?? '').isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: AppDimensions.roundedDefault,
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Text(
                        story['caption']!,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySm(color: Colors.white)
                            .copyWith(height: 1.4),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _replyController,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'Reply to $authorName...',
                            hintStyle: AppTextStyles.bodySm(
                              color: Colors.white60,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: AppDimensions.roundedFull,
                              borderSide: const BorderSide(
                                color: Colors.white30,
                              ),
                            ),
                            filled: true,
                            fillColor: Colors.black45,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                          ),
                          onSubmitted: (val) async {
                            final text = val.trim();
                            if (text.isEmpty) return;
                            _replyController.clear();
                            final storyId = story['id'] ?? '';
                            if (storyId.isNotEmpty) {
                              await DatabaseService.instance.addExploreComment(
                                storyId,
                                text,
                              );
                            }
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: AppColors.primary,
                                content: Text('Reply sent to $authorName!'),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      IconButton(
                        icon: const Icon(
                          Icons.favorite,
                          color: AppColors.primary,
                          size: 28,
                        ),
                        onPressed: () async {
                          final storyId = story['id'] ?? '';
                          if (storyId.isNotEmpty) {
                            await DatabaseService.instance
                                .toggleExplorePostLike(storyId, true);
                          }
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.primary,
                              content: Text('Spark sent to $authorName!'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
