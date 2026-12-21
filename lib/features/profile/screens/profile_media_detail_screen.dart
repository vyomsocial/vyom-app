import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../core/services/database_service.dart';
import '../../../core/services/storage_media_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/post_timestamp_formatter.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_media_item.dart';

class ProfileMediaDetailScreen extends StatefulWidget {
  const ProfileMediaDetailScreen({
    super.key,
    required this.item,
    this.items,
    this.initialIndex = 0,
    this.ownerAvatarUrl = '',
    this.ownerUsername,
  });

  final ProfileMediaItem item;
  final List<ProfileMediaItem>? items;
  final int initialIndex;
  final String ownerAvatarUrl;
  final String? ownerUsername;

  @override
  State<ProfileMediaDetailScreen> createState() =>
      _ProfileMediaDetailScreenState();
}

class _ProfileMediaDetailScreenState extends State<ProfileMediaDetailScreen> {
  VideoPlayerController? _videoController;
  Timer? _accessRefreshTimer;
  StreamSubscription<String>? _blockedUserSubscription;
  bool _videoFailed = false;
  bool _refreshingVideo = false;
  final Set<String> _likedIds = {};
  final Set<String> _savedIds = {};
  final Set<String> _pendingLikeIds = {};

  @override
  void initState() {
    super.initState();
    if (widget.items == null && widget.item.isVideo) {
      _watchForBlock();
      _initializeVideo();
    }
    if (widget.items != null) {
      _hydrateSavedState();
    }
  }

  Future<void> _hydrateSavedState() async {
    try {
      final saved = await DatabaseService.instance.fetchSavedPostIds();
      if (!mounted || saved.isEmpty) return;
      setState(() => _savedIds.addAll(saved));
    } catch (_) {}
  }

  void _watchForBlock() {
    final service = StorageMediaService.instance;
    final ownerId = service.ownerIdForReference(widget.item.videoUrl);
    if (ownerId == null) return;
    _blockedUserSubscription = service.blockedUsers.listen((blockedUserId) {
      if (blockedUserId == ownerId) _stopProtectedVideo();
    });
  }

  Future<void> _initializeVideo() async {
    try {
      final playbackUrl = await StorageMediaService.instance.resolvePlaybackUrl(
        widget.item.videoUrl,
      );
      if (!mounted || _videoFailed) return;
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(playbackUrl),
      );
      _videoController = controller;
      await controller.initialize();
      await controller.play();
      if (!mounted || _videoFailed) {
        await controller.dispose();
        return;
      }
      setState(() {});
      _startAccessRefresh();
    } catch (error) {
      debugPrint('Could not open selected profile video: $error');
      if (mounted) setState(() => _videoFailed = true);
    }
  }

  void _startAccessRefresh() {
    if (!StorageMediaService.instance.isProtectedReference(
      widget.item.videoUrl,
    )) {
      return;
    }
    _accessRefreshTimer?.cancel();
    _accessRefreshTimer = Timer.periodic(
      StorageMediaService.playbackRefreshInterval,
      (_) => _refreshProtectedVideo(),
    );
  }

  Future<void> _refreshProtectedVideo() async {
    final current = _videoController;
    if (_refreshingVideo || current == null || _videoFailed) return;
    _refreshingVideo = true;
    try {
      final refreshed = await StorageMediaService.instance
          .refreshVideoController(
            source: widget.item.videoUrl,
            current: current,
          );
      if (!mounted || current != _videoController || _videoFailed) {
        await refreshed.dispose();
        return;
      }
      setState(() => _videoController = refreshed);
      await current.dispose();
    } catch (error) {
      debugPrint('Protected profile video access refresh failed: $error');
      await _stopProtectedVideo();
    } finally {
      _refreshingVideo = false;
    }
  }

  Future<void> _stopProtectedVideo() async {
    _accessRefreshTimer?.cancel();
    final current = _videoController;
    _videoController = null;
    if (mounted) setState(() => _videoFailed = true);
    if (current != null) {
      await current.pause();
      await current.dispose();
    }
  }

  @override
  void dispose() {
    _accessRefreshTimer?.cancel();
    _blockedUserSubscription?.cancel();
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final feedList = widget.items;
    if (feedList != null && feedList.isNotEmpty) {
      return _buildScrollableFeed(context, feedList);
    }

    final item = widget.item;
    final fullTime = PostTimestampFormatter.formatFullLocal(item.createdAt);
    final isTextOnly = !item.hasMedia;
    return Scaffold(
      backgroundColor: isTextOnly ? AppColors.background : Colors.black,
      appBar: AppBar(
        backgroundColor: isTextOnly ? AppColors.background : Colors.black,
        foregroundColor: isTextOnly ? AppColors.onSurface : Colors.white,
        title: Text(
          item.ownerName,
          style: AppTextStyles.titleSm(
            color: isTextOnly ? AppColors.onSurface : Colors.white,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (item.hasMedia)
              AspectRatio(
                aspectRatio: item.isVideo
                    ? (_videoController?.value.isInitialized == true
                          ? _videoController!.value.aspectRatio
                          : 9 / 16)
                    : 1,
                child: _buildSelectedMedia(),
              ),
            if (item.caption.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  item.caption,
                  style: AppTextStyles.bodyMd(
                    color: isTextOnly ? AppColors.onSurface : Colors.white,
                  ),
                ),
              ),
            if (fullTime.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Text(
                  'Published $fullTime',
                  style: AppTextStyles.caption(
                    color: isTextOnly
                        ? AppColors.onSurfaceVariant
                        : Colors.white60,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedMedia() {
    final item = widget.item;
    if (item.isVideo) {
      final controller = _videoController;
      if (_videoFailed) {
        return _mediaUnavailable('This video could not be played.');
      }
      if (controller == null || !controller.value.isInitialized) {
        return Center(
          child: item.thumbnailUrl.isNotEmpty
              ? VyomNetworkImage(
                  imageUrl: item.thumbnailUrl,
                  fit: BoxFit.contain,
                )
              : const CircularProgressIndicator(color: AppColors.primary),
        );
      }
      return GestureDetector(
        onTap: _togglePlayback,
        child: Stack(
          alignment: Alignment.center,
          children: [
            VideoPlayer(controller),
            if (!controller.value.isPlaying)
              const Icon(Icons.play_circle_fill, color: Colors.white, size: 64),
            Positioned(
              left: 12,
              right: 12,
              bottom: 8,
              child: VideoProgressIndicator(
                controller,
                allowScrubbing: true,
                colors: const VideoProgressColors(
                  playedColor: AppColors.primary,
                  bufferedColor: Colors.white54,
                  backgroundColor: Colors.white24,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (item.imageUrl.isEmpty) {
      return _mediaUnavailable('This post has no attached image.');
    }
    return VyomNetworkImage(imageUrl: item.imageUrl, fit: BoxFit.contain);
  }

  Future<void> _toggleLike(String postId) async {
    if (postId.isEmpty || _pendingLikeIds.contains(postId)) return;
    final wasLiked = _likedIds.contains(postId);
    setState(() {
      _pendingLikeIds.add(postId);
      if (wasLiked) {
        _likedIds.remove(postId);
      } else {
        _likedIds.add(postId);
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
            _likedIds.add(postId);
          } else {
            _likedIds.remove(postId);
          }
        });
      }
    } finally {
      if (mounted) setState(() => _pendingLikeIds.remove(postId));
    }
  }

  Future<void> _toggleSave(String postId) async {
    if (postId.isEmpty) return;
    final wasSaved = _savedIds.contains(postId);
    setState(() {
      if (wasSaved) {
        _savedIds.remove(postId);
      } else {
        _savedIds.add(postId);
      }
    });
    final ok = await DatabaseService.instance.togglePostBookmark(
      postId,
      !wasSaved,
    );
    if (!ok && mounted) {
      setState(() {
        if (wasSaved) {
          _savedIds.add(postId);
        } else {
          _savedIds.remove(postId);
        }
      });
    }
  }

  Future<void> _openCommentsSheet(ProfileMediaItem post) async {
    final postId = post.id;
    if (postId.isEmpty) return;
    final commentCtrl = TextEditingController();
    List<Map<String, dynamic>> comments = await DatabaseService.instance
        .fetchExploreComments(postId);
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
                            'No comments yet. Start the conversation!',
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
                          hintText: 'Write a comment...',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(
                        Icons.send_rounded,
                        color: AppColors.primary,
                      ),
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

  Widget _buildScrollableFeed(
    BuildContext context,
    List<ProfileMediaItem> feedList,
  ) {
    final safeStart = widget.initialIndex.clamp(0, feedList.length - 1);
    final ordered = feedList.sublist(safeStart);
    final isPhotoFeed = ordered.any((e) => e.imageUrl.trim().isNotEmpty);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final borderCol = ThemeController.borderColor(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: textCol,
        title: Text(
          isPhotoFeed
              ? '${widget.item.ownerName} • Photos'
              : '${widget.item.ownerName} • Posts',
          style: AppTextStyles.titleSm(color: textCol),
        ),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: ordered.length,
        separatorBuilder: (_, _) => Divider(height: 1, color: borderCol),
        itemBuilder: (context, index) {
          final post = ordered[index];
          final relTime = PostTimestampFormatter.formatRelative(post.createdAt);
          final isLiked = _likedIds.contains(post.id);
          final isSaved = _savedIds.contains(post.id);
          final hasImage = post.imageUrl.trim().isNotEmpty;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: Row(
                  children: [
                    ClipOval(
                      child: SizedBox(
                        width: 38,
                        height: 38,
                        child: widget.ownerAvatarUrl.trim().isNotEmpty
                            ? VyomNetworkImage(
                                imageUrl: widget.ownerAvatarUrl,
                                fit: BoxFit.cover,
                                memCacheWidth: 96,
                              )
                            : Container(
                                color: AppColors.primary.withValues(
                                  alpha: 0.14,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  post.ownerName.isNotEmpty
                                      ? post.ownerName[0].toUpperCase()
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
                          Text(
                            post.ownerName,
                            style: AppTextStyles.titleSm(color: textCol),
                          ),
                          if ((widget.ownerUsername ?? '').isNotEmpty ||
                              relTime.isNotEmpty)
                            Text(
                              [
                                if ((widget.ownerUsername ?? '').isNotEmpty)
                                  '@${widget.ownerUsername}',
                                if (relTime.isNotEmpty) relTime,
                              ].join(' · '),
                              style: AppTextStyles.caption(color: subCol),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (hasImage)
                AspectRatio(
                  aspectRatio: 1,
                  child: VyomNetworkImage(
                    imageUrl: post.imageUrl,
                    fit: BoxFit.cover,
                  ),
                ),
              if (!hasImage && post.caption.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
                  child: Text(
                    post.caption,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: textCol,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => _toggleLike(post.id),
                      icon: Icon(
                        isLiked ? Icons.favorite : Icons.favorite_border,
                        color: isLiked ? AppColors.error : subCol,
                        size: 22,
                      ),
                    ),
                    IconButton(
                      onPressed: () => _openCommentsSheet(post),
                      icon: Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: subCol,
                        size: 20,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => _toggleSave(post.id),
                      icon: Icon(
                        isSaved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: isSaved ? AppColors.primary : subCol,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasImage &&
                  post.caption.trim().isNotEmpty &&
                  post.caption != 'Photo')
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: RichText(
                    text: TextSpan(
                      style: AppTextStyles.bodySm(color: textCol),
                      children: [
                        TextSpan(
                          text: '${post.ownerName} ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: post.caption),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _togglePlayback() async {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
    if (mounted) setState(() {});
  }

  Widget _mediaUnavailable(String message) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.broken_image_outlined,
            color: Colors.white70,
            size: 40,
          ),
          const SizedBox(height: 8),
          Text(message, style: AppTextStyles.bodySm(color: Colors.white70)),
        ],
      ),
    );
  }
}
