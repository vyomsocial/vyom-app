import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../services/storage_media_service.dart';
import '../../theme/app_colors.dart';

/// Resolves private R2 media references with short-lived signed URLs.
class VyomNetworkImage extends StatefulWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final int memCacheWidth;
  final Widget? errorWidget;

  const VyomNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.memCacheWidth = 600,
    this.errorWidget,
  });

  static const _privateMediaScheme = 'vyom-private';
  static const _privateBuckets = {
    'avatars',
    'photos',
    'profile-photos',
    'private-profile-media',
    'chat-media',
  };

  static bool isNetworkReference(String value) {
    final trimmed = value.trim();
    return trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('$_privateMediaScheme://') ||
        trimmed.startsWith('r2://');
  }

  /// Pre-warm only publicly fetchable images; signed URLs must not be disk cached.
  static void precacheUrls(
    BuildContext context,
    Iterable<String> urls, {
    int maxCount = 8,
    int maxWidthDiskCache = 800,
  }) {
    var count = 0;
    for (final raw in urls) {
      if (count >= maxCount) break;
      final url = raw.trim();
      if (url.isEmpty) continue;
      if (url.startsWith('http://') || url.startsWith('https://')) {
        final reference = _parseStorageReference(url);
        if (reference?.requiresSignedUrl == true) continue;
        count++;
        precacheImage(
          CachedNetworkImageProvider(url, maxWidth: maxWidthDiskCache),
          context,
        ).catchError((_) {});
      } else if (url.startsWith('r2://') ||
          url.startsWith('$_privateMediaScheme://')) {
        count++;
        StorageMediaService.instance
            .resolvePlaybackUrl(url)
            .then((signed) {
              if (!context.mounted) return;
              precacheImage(
                CachedNetworkImageProvider(
                  signed,
                  cacheKey: url,
                  maxWidth: maxWidthDiskCache,
                ),
                context,
              ).catchError((_) {});
            })
            .catchError((_) {});
      }
    }
  }

  @override
  State<VyomNetworkImage> createState() => _VyomNetworkImageState();
}

class _VyomNetworkImageState extends State<VyomNetworkImage> {
  Future<String>? _signedUrlFuture;
  String? _signedSource;
  String? _resolvedSignedUrl;
  int _signedRetryCount = 0;
  bool _signedAccessRevoked = false;
  Timer? _signedRefreshTimer;
  StreamSubscription<String>? _blockedUserSubscription;

  @override
  void initState() {
    super.initState();
    _watchForBlock(widget.imageUrl);
  }

  @override
  void didUpdateWidget(covariant VyomNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _signedRefreshTimer?.cancel();
      _signedUrlFuture = null;
      _signedSource = null;
      _resolvedSignedUrl = null;
      _signedRetryCount = 0;
      _signedAccessRevoked = false;
      _watchForBlock(widget.imageUrl);
    }
  }

  void _watchForBlock(String source) {
    _blockedUserSubscription?.cancel();
    final ownerId = StorageMediaService.instance.ownerIdForReference(source);
    if (ownerId == null) return;
    _blockedUserSubscription = StorageMediaService.instance.blockedUsers.listen(
      (blockedUserId) {
        if (!mounted || blockedUserId != ownerId) return;
        final signedUrl = _resolvedSignedUrl;
        if (signedUrl != null) {
          _evictSignedImage(signedUrl);
        }
        _signedRefreshTimer?.cancel();
        setState(() {
          _signedUrlFuture = null;
          _signedSource = null;
          _resolvedSignedUrl = null;
          _signedAccessRevoked = true;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.imageUrl.trim();
    if (source.isEmpty) return widget.errorWidget ?? _buildFallback();

    final reference = _parseStorageReference(source);
    if (reference?.requiresSignedUrl == true) {
      return _buildSignedImage(reference!);
    }
    if (!source.startsWith('http://') && !source.startsWith('https://')) {
      if (source.startsWith('${VyomNetworkImage._privateMediaScheme}://') ||
          source.startsWith('r2://')) {
        return widget.errorWidget ?? _buildFallback();
      }
      return Image.asset(
        source,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        cacheWidth: widget.memCacheWidth,
        errorBuilder: (_, _, _) => _buildFallback(),
      );
    }

    return CachedNetworkImage(
      imageUrl: source,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      memCacheWidth: widget.memCacheWidth,
      maxWidthDiskCache: widget.memCacheWidth * 2,
      fadeInDuration: const Duration(milliseconds: 120),
      fadeOutDuration: const Duration(milliseconds: 80),
      placeholder: (context, url) => _buildPlaceholder(),
      errorWidget: (context, url, error) {
        if (reference != null) return _buildSignedImage(reference);
        return widget.errorWidget ?? _buildFallback();
      },
    );
  }

  Widget _buildSignedImage(_StorageReference reference) {
    if (_signedAccessRevoked) {
      return widget.errorWidget ?? _buildFallback();
    }
    final future = _getSignedUrl(reference);
    return FutureBuilder<String>(
      future: future,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          if (snapshot.hasError) {
            return widget.errorWidget ?? _buildFallback();
          }
          return _buildPlaceholder();
        }
        return CachedNetworkImage(
          imageUrl: snapshot.data!,
          cacheKey: reference.source,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          memCacheWidth: widget.memCacheWidth,
          maxWidthDiskCache: widget.memCacheWidth * 2,
          fadeInDuration: const Duration(milliseconds: 100),
          fadeOutDuration: const Duration(milliseconds: 60),
          placeholder: (context, url) => _buildPlaceholder(),
          errorWidget: (context, url, error) {
            if (_signedRetryCount == 0) {
              _signedRetryCount++;
              _refreshSignedUrl(reference);
              return _buildPlaceholder();
            }
            return widget.errorWidget ?? _buildFallback();
          },
        );
      },
    );
  }

  Future<String> _getSignedUrl(_StorageReference reference) {
    if (_signedUrlFuture == null || _signedSource != reference.source) {
      _signedSource = reference.source;
      _signedUrlFuture = StorageMediaService.instance
          .resolvePlaybackUrl(reference.source)
          .then((url) {
            if (mounted && _signedSource == reference.source) {
              _resolvedSignedUrl = url;
              _scheduleSignedRefresh(reference);
            }
            return url;
          });
    }
    return _signedUrlFuture!;
  }

  void _scheduleSignedRefresh(_StorageReference reference) {
    _signedRefreshTimer?.cancel();
    _signedRefreshTimer = Timer(
      StorageMediaService.playbackRefreshInterval,
      () => _refreshSignedUrl(reference),
    );
  }

  Future<void> _refreshSignedUrl(_StorageReference reference) async {
    if (!mounted || _signedSource != reference.source) return;
    try {
      StorageMediaService.instance.invalidateSignedUrl(reference.source);
      final refreshed = await StorageMediaService.instance.resolvePlaybackUrl(
        reference.source,
      );
      if (!mounted || _signedSource != reference.source) return;
      final oldUrl = _resolvedSignedUrl;
      if (oldUrl != null && oldUrl != refreshed) {
        _evictSignedImage(oldUrl);
      }
      setState(() {
        _signedUrlFuture = Future.value(refreshed);
        _resolvedSignedUrl = refreshed;
        _signedRetryCount = 0;
      });
      _scheduleSignedRefresh(reference);
    } catch (_) {
      if (!mounted || _signedSource != reference.source) return;
      final oldUrl = _resolvedSignedUrl;
      if (oldUrl != null) _evictSignedImage(oldUrl);
      _signedRefreshTimer?.cancel();
      setState(() {
        _signedUrlFuture = null;
        _resolvedSignedUrl = null;
        _signedAccessRevoked = true;
      });
    }
  }

  void _evictSignedImage(String url) {
    unawaited(CachedNetworkImage.evictFromCache(url).catchError((_) => false));
  }

  @override
  void dispose() {
    _signedRefreshTimer?.cancel();
    _blockedUserSubscription?.cancel();
    super.dispose();
  }

  Widget _buildPlaceholder() => Container(
    width: widget.width,
    height: widget.height,
    color: AppColors.surfaceContainerLow,
  );

  Widget _buildFallback() {
    return Container(
      width: widget.width,
      height: widget.height,
      color: AppColors.surfaceContainerHigh,
      child: const Icon(Icons.person_outline, color: AppColors.primary),
    );
  }
}

_StorageReference? _parseStorageReference(String source) {
  final uri = Uri.tryParse(source);
  if (uri == null) return null;

  if (uri.scheme == 'r2') {
    final segments = uri.pathSegments;
    if (segments.length == 1 &&
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
          caseSensitive: false,
        ).hasMatch(uri.host) &&
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
          caseSensitive: false,
        ).hasMatch(segments.single)) {
      return _StorageReference(source: source, requiresSignedUrl: true);
    }
    return null;
  }

  if (uri.scheme == VyomNetworkImage._privateMediaScheme) {
    final bucket = uri.host;
    final path = uri.pathSegments.join('/');
    if (VyomNetworkImage._privateBuckets.contains(bucket) && path.isNotEmpty) {
      return _StorageReference(source: source, requiresSignedUrl: true);
    }
    return null;
  }

  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  final segments = uri.pathSegments;
  final objectIndex = segments.indexOf('object');
  if (objectIndex < 0 ||
      objectIndex + 2 >= segments.length ||
      !{
        'public',
        'sign',
        'authenticated',
      }.contains(segments[objectIndex + 1])) {
    return null;
  }

  final bucket = segments[objectIndex + 2];
  if (!VyomNetworkImage._privateBuckets.contains(bucket)) return null;
  final path = segments.skip(objectIndex + 3).join('/');
  if (path.isEmpty) return null;
  return _StorageReference(source: source, requiresSignedUrl: true);
}

class _StorageReference {
  const _StorageReference({
    required this.source,
    required this.requiresSignedUrl,
  });

  final String source;
  final bool requiresSignedUrl;
}
