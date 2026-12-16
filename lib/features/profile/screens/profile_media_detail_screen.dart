import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../core/services/storage_media_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../../../models/profile_media_item.dart';

class ProfileMediaDetailScreen extends StatefulWidget {
  const ProfileMediaDetailScreen({super.key, required this.item});

  final ProfileMediaItem item;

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

  @override
  void initState() {
    super.initState();
    if (widget.item.isVideo) {
      _watchForBlock();
      _initializeVideo();
    }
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
    final item = widget.item;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          item.ownerName,
          style: AppTextStyles.titleSm(color: Colors.white),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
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
                padding: const EdgeInsets.all(16),
                child: Text(
                  item.caption,
                  style: AppTextStyles.bodyMd(color: Colors.white),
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
