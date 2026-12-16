import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../core/services/storage_media_service.dart';
import '../../../core/widgets/images/vyom_network_image.dart';

class CommunityPostMedia extends StatelessWidget {
  const CommunityPostMedia({super.key, required this.mediaUrl, this.mediaType});

  final String mediaUrl;
  final String? mediaType;

  @override
  Widget build(BuildContext context) {
    if (mediaType?.toLowerCase() == 'video') {
      return _CommunityPostVideo(mediaUrl: mediaUrl);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: VyomNetworkImage(
        imageUrl: mediaUrl,
        width: double.infinity,
        height: 200,
        fit: BoxFit.cover,
      ),
    );
  }
}

class _CommunityPostVideo extends StatefulWidget {
  const _CommunityPostVideo({required this.mediaUrl});

  final String mediaUrl;

  @override
  State<_CommunityPostVideo> createState() => _CommunityPostVideoState();
}

class _CommunityPostVideoState extends State<_CommunityPostVideo> {
  VideoPlayerController? _controller;
  Timer? _accessRefreshTimer;
  StreamSubscription<String>? _blockedUserSubscription;
  bool _isLoading = false;
  bool _isRefreshing = false;
  bool _hasError = false;
  bool _accessRevoked = false;

  @override
  void initState() {
    super.initState();
    final service = StorageMediaService.instance;
    final ownerId = service.ownerIdForReference(widget.mediaUrl);
    if (ownerId != null) {
      _blockedUserSubscription = service.blockedUsers.listen((blockedUserId) {
        if (blockedUserId == ownerId) _stopVideoForBlockedUser();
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

  Future<void> _togglePlayback() async {
    if (_isLoading || _accessRevoked) return;
    final current = _controller;
    if (current != null) {
      try {
        if (current.value.isPlaying) {
          await current.pause();
        } else {
          await current.play();
          _startAccessRefresh();
        }
        if (mounted) setState(() {});
      } catch (error) {
        debugPrint('Community post video playback failed: $error');
        if (mounted) setState(() => _hasError = true);
      }
      return;
    }

    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    VideoPlayerController? controller;
    try {
      final playbackUrl = await StorageMediaService.instance.resolvePlaybackUrl(
        widget.mediaUrl,
      );
      controller = VideoPlayerController.networkUrl(Uri.parse(playbackUrl));
      _controller = controller;
      await controller.initialize();
      await controller.setLooping(true);
      if (!mounted || _accessRevoked) {
        await controller.dispose();
        return;
      }
      await controller.play();
      if (!mounted || _accessRevoked) {
        await controller.dispose();
        return;
      }
      setState(() {});
      _startAccessRefresh();
    } catch (error) {
      debugPrint('Could not load community post video: $error');
      if (identical(_controller, controller)) _controller = null;
      await controller?.dispose();
      if (mounted) setState(() => _hasError = true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _startAccessRefresh() {
    if (!StorageMediaService.instance.isProtectedReference(widget.mediaUrl)) {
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
    if (_isRefreshing || current == null || _accessRevoked) return;
    _isRefreshing = true;
    try {
      final refreshed = await StorageMediaService.instance
          .refreshVideoController(source: widget.mediaUrl, current: current);
      if (!mounted || current != _controller || _accessRevoked) {
        await refreshed.dispose();
        return;
      }
      setState(() => _controller = refreshed);
      await current.dispose();
    } catch (error) {
      debugPrint('Community post video access refresh failed: $error');
      await _stopVideoForBlockedUser();
    } finally {
      _isRefreshing = false;
    }
  }

  Future<void> _stopVideoForBlockedUser() async {
    _accessRefreshTimer?.cancel();
    final current = _controller;
    _controller = null;
    if (mounted) setState(() => _accessRevoked = true);
    if (current != null) {
      await current.pause();
      await current.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final initialized = controller?.value.isInitialized == true;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: GestureDetector(
        onTap: _togglePlayback,
        child: SizedBox(
          width: double.infinity,
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (initialized)
                SizedBox.expand(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: controller!.value.size.width,
                      height: controller.value.size.height,
                      child: VideoPlayer(controller),
                    ),
                  ),
                )
              else
                const ColoredBox(
                  color: Colors.black87,
                  child: SizedBox.expand(),
                ),
              if (_isLoading)
                const CircularProgressIndicator(color: Colors.white)
              else if (_accessRevoked)
                const Text(
                  'Video is no longer available',
                  style: TextStyle(color: Colors.white),
                )
              else if (_hasError)
                const Text(
                  'Could not load video. Tap to retry.',
                  style: TextStyle(color: Colors.white),
                  textAlign: TextAlign.center,
                )
              else if (!initialized || controller!.value.isPlaying == false)
                const Icon(
                  Icons.play_circle_fill_rounded,
                  size: 56,
                  color: Colors.white,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
