import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:video_player/video_player.dart';

typedef R2FunctionInvoker = Future<Map<String, dynamic>> Function(
  Map<String, dynamic> body,
);
typedef R2ObjectUploader = Future<void> Function(
  Uri url,
  Uint8List bytes,
  String contentType,
);
typedef LegacyStorageUrlResolver = Future<String> Function(
  String bucket,
  String path,
);

/// Lifecycle stages for any media upload and publishing workflow.
enum MediaUploadStage {
  idle,
  selecting,
  validating,
  preparing,
  uploading,
  savingMetadata,
  publishing,
  completed,
  failed,
  cancelled,
}

enum MediaKind { image, video, document }

@immutable
class MediaValidationResult {
  final bool isValid;
  final String? errorMessage;
  final String normalizedExtension;
  final String? mimeType;

  const MediaValidationResult({
    required this.isValid,
    this.errorMessage,
    required this.normalizedExtension,
    this.mimeType,
  });
}

class R2MediaException implements Exception {
  const R2MediaException(this.message);

  final String message;

  @override
  String toString() => message;
}

class StorageMediaService {
  StorageMediaService._()
    : _functionInvoker = null,
      _objectUploader = null,
      _legacyStorageUrlResolver = null;

  static final StorageMediaService instance = StorageMediaService._();
  static final StreamController<String> _blockedUsers =
      StreamController<String>.broadcast();

  @visibleForTesting
  StorageMediaService.forTesting(
    this._functionInvoker, {
    R2ObjectUploader? objectUploader,
    LegacyStorageUrlResolver? legacyStorageUrlResolver,
  }) : _objectUploader = objectUploader,
       _legacyStorageUrlResolver = legacyStorageUrlResolver;

  final R2FunctionInvoker? _functionInvoker;
  final R2ObjectUploader? _objectUploader;
  final LegacyStorageUrlResolver? _legacyStorageUrlResolver;

  static const signedUrlLifetimeSeconds = 60;
  static const playbackRefreshInterval = Duration(seconds: 40);
  static const Duration uploadTimeout = Duration(minutes: 10);

  static const photosBucketMaxBytes = 10 * 1024 * 1024; // 10 MB
  static const vibeVideoMaxBytes = 250 * 1024 * 1024; // 250 MB
  static const chatMediaBucketMaxBytes = 25 * 1024 * 1024; // 25 MB
  static const verificationBucketMaxBytes = 50 * 1024 * 1024; // 50 MB

  static const photosBucketMimeTypes = {
    'image/jpeg',
    'image/png',
    'image/webp',
    'video/mp4',
    'video/quicktime',
    'video/mov',
    'video/m4v',
    'video/x-m4v',
  };

  static const chatMediaBucketMimeTypes = {
    'image/jpeg',
    'image/png',
    'image/webp',
    'video/mp4',
    'video/quicktime',
    'audio/mp4',
    'audio/aac',
    'audio/mpeg',
    'audio/wav',
    'audio/ogg',
    'application/pdf',
  };

  /// Document formats currently supported by chat. Keep this allowlist narrower
  /// than the general chat-media image/video/audio allowlist.
  static const chatDocumentExtensions = {'pdf'};

  static const _storageBuckets = {
    'avatars',
    'photos',
    'profile-photos',
    'private-profile-media',
    'chat-media',
    'verification-docs',
  };

  final Map<String, ({String url, DateTime expiresAt})> _signedUrlCache = {};
  final Map<String, Future<String>> _inFlightUrlResolutions = {};
  static const _r2SignedUrlCacheTtl = Duration(
    seconds: signedUrlLifetimeSeconds - 10,
  );
  static const _legacySignedUrlCacheTtl = Duration(minutes: 55);

  Stream<String> get blockedUsers => _blockedUsers.stream;

  void notifyUserBlocked(String userId) {
    if (userId.isNotEmpty) _blockedUsers.add(userId);
  }

  bool isProtectedReference(String source) =>
      _parseStorageReference(source.trim()) != null;

  String? ownerIdForReference(String source) =>
      _parseStorageReference(source.trim())?.ownerId;

  /// Normalizes a file extension (without leading dot) and resolves its MIME type.
  static String normalizeExtension(
    String rawPathOrExt, {
    String fallback = '',
  }) {
    final trimmed = rawPathOrExt.trim();
    if (trimmed.isEmpty) return fallback;
    final segment = trimmed.contains('.') ? trimmed.split('.').last : trimmed;
    final clean = segment.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toLowerCase();
    return clean.isEmpty ? fallback : clean;
  }

  /// Resolves an accurate MIME type from a file extension or filename.
  static String? detectMimeType(
    String rawPathOrExt, {
    MediaKind? fallbackKind,
  }) {
    final ext = normalizeExtension(rawPathOrExt);
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'm4v':
        return 'video/x-m4v';
      case 'aac':
        return 'audio/aac';
      case 'm4a':
        return 'audio/mp4';
      case 'mp3':
        return 'audio/mpeg';
      case 'wav':
        return 'audio/wav';
      case 'ogg':
        return 'audio/ogg';
      case 'pdf':
        return 'application/pdf';
      default:
        if (fallbackKind == MediaKind.image && ext.isEmpty) return 'image/jpeg';
        if (fallbackKind == MediaKind.video && ext.isEmpty) return 'video/mp4';
        return null;
    }
  }

  /// Validates media bytes, file size, and MIME type against bucket rules.
  static MediaValidationResult validateMedia({
    required Uint8List bytes,
    required String bucket,
    required String rawPathOrExt,
    MediaKind? fallbackKind,
  }) {
    if (bytes.isEmpty) {
      return const MediaValidationResult(
        isValid: false,
        errorMessage: 'The selected file is empty.',
        normalizedExtension: '',
      );
    }

    final maxBytes = switch (bucket) {
      'vibe-videos' || 'reels' => vibeVideoMaxBytes,
      'chat-media' => chatMediaBucketMaxBytes,
      'verification-docs' => verificationBucketMaxBytes,
      _ => photosBucketMaxBytes,
    };

    if (bytes.length > maxBytes) {
      final maxMb = (maxBytes / (1024 * 1024)).round();
      return MediaValidationResult(
        isValid: false,
        errorMessage: 'File is too large. Maximum allowed size is $maxMb MB.',
        normalizedExtension: normalizeExtension(rawPathOrExt),
      );
    }

    final ext = normalizeExtension(
      rawPathOrExt,
      fallback: fallbackKind == MediaKind.video
          ? 'mp4'
          : fallbackKind == MediaKind.document
          ? 'pdf'
          : 'jpg',
    );
    final mime = detectMimeType(ext, fallbackKind: fallbackKind);

    if (bucket == 'chat-media' &&
        fallbackKind == MediaKind.document &&
        !chatDocumentExtensions.contains(ext)) {
      return MediaValidationResult(
        isValid: false,
        errorMessage: 'Only PDF documents are supported in chat.',
        normalizedExtension: ext,
        mimeType: mime,
      );
    }

    final allowedMimes = switch (bucket) {
      'chat-media' => chatMediaBucketMimeTypes,
      'photos' => photosBucketMimeTypes,
      'private-profile-media' ||
      'avatars' ||
      'profile-photos' => const {'image/jpeg', 'image/png', 'image/webp'},
      _ => photosBucketMimeTypes,
    };

    if (mime == null || !allowedMimes.contains(mime)) {
      return MediaValidationResult(
        isValid: false,
        errorMessage: 'Unsupported file format (.$ext).',
        normalizedExtension: ext,
        mimeType: mime,
      );
    }

    if (bucket == 'chat-media' && !_hasValidFileSignature(bytes, mime)) {
      return MediaValidationResult(
        isValid: false,
        errorMessage: 'File contents do not match the selected file type.',
        normalizedExtension: ext,
        mimeType: mime,
      );
    }

    return MediaValidationResult(
      isValid: true,
      normalizedExtension: ext,
      mimeType: mime,
    );
  }

  static bool _hasValidFileSignature(Uint8List bytes, String mime) {
    bool startsWithBytes(List<int> prefix) {
      if (bytes.length < prefix.length) return false;
      for (var i = 0; i < prefix.length; i++) {
        if (bytes[i] != prefix[i]) return false;
      }
      return true;
    }

    bool asciiAt(int offset, String value) {
      if (bytes.length < offset + value.length) return false;
      for (var i = 0; i < value.length; i++) {
        if (bytes[offset + i] != value.codeUnitAt(i)) return false;
      }
      return true;
    }

    switch (mime) {
      case 'application/pdf':
        if (!asciiAt(0, '%PDF-')) return false;
        final tailStart = bytes.length > 1024 ? bytes.length - 1024 : 0;
        return String.fromCharCodes(bytes.sublist(tailStart)).contains('%%EOF');
      case 'image/jpeg':
        return bytes.length >= 3 &&
            bytes[0] == 0xff &&
            bytes[1] == 0xd8 &&
            bytes[2] == 0xff;
      case 'image/png':
        return startsWithBytes(const [
          0x89,
          0x50,
          0x4e,
          0x47,
          0x0d,
          0x0a,
          0x1a,
          0x0a,
        ]);
      case 'image/webp':
        return asciiAt(0, 'RIFF') && asciiAt(8, 'WEBP');
      case 'video/mp4':
      case 'video/quicktime':
      case 'video/x-m4v':
      case 'audio/mp4':
        return bytes.length >= 12 && asciiAt(4, 'ftyp');
      case 'audio/aac':
        return bytes.length >= 2 &&
            bytes[0] == 0xff &&
            (bytes[1] & 0xf6) == 0xf0;
      case 'audio/mpeg':
        return asciiAt(0, 'ID3') ||
            (bytes.length >= 2 &&
                bytes[0] == 0xff &&
                (bytes[1] & 0xe0) == 0xe0);
      case 'audio/wav':
        return asciiAt(0, 'RIFF') && asciiAt(8, 'WAVE');
      case 'audio/ogg':
        return asciiAt(0, 'OggS');
      default:
        return false;
    }
  }

  /// Sanitizes a filename to prevent path traversal or invalid storage keys.
  static String sanitizeFileName(String name) {
    final base = name.split(RegExp(r'[/\\]')).last.trim();
    final safe = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return safe.isEmpty
        ? 'media_${DateTime.now().millisecondsSinceEpoch}'
        : safe;
  }

  /// Uploads directly to R2 using a short-lived URL issued by the server.
  Future<String> uploadBinaryWithRetry({
    required String purpose,
    required Uint8List bytes,
    required String contentType,
    String? idempotencyKey,
    int maxRetries = 2,
    void Function(double progress, MediaUploadStage stage)? onProgress,
  }) async {
    if (bytes.isEmpty) {
      throw const R2MediaException('The selected file is empty.');
    }
    final requestId = idempotencyKey ?? const Uuid().v4();
    if (!_isUuid(requestId)) {
      throw ArgumentError.value(requestId, 'idempotencyKey', 'Must be a UUID.');
    }

    Object? lastError;
    for (int attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        onProgress?.call(0.1, MediaUploadStage.uploading);
        final initialized = await _invokeR2Function({
          'action': 'init-upload',
          'purpose': purpose,
          'contentType': contentType,
          'byteSize': bytes.length,
          'idempotencyKey': requestId,
        });
        final reference = initialized['reference']?.toString();
        final mediaId = initialized['mediaId']?.toString();
        if (reference == null || mediaId == null) {
          throw const R2MediaException(
            'R2 did not return a valid media reference.',
          );
        }
        if (initialized['alreadyUploaded'] != true) {
          final uploadUrl = initialized['uploadUrl']?.toString();
          final parsedUploadUrl = uploadUrl == null
              ? null
              : Uri.tryParse(uploadUrl);
          if (parsedUploadUrl == null || !_isR2Url(parsedUploadUrl)) {
            throw const R2MediaException(
              'R2 did not return a secure upload URL.',
            );
          }
          await _putR2Object(
            parsedUploadUrl,
            bytes,
            contentType,
            onProgress: onProgress,
          );
        }
        onProgress?.call(0.85, MediaUploadStage.savingMetadata);
        final completed = await _invokeR2Function({
          'action': 'complete-upload',
          'mediaId': mediaId,
        });
        final completedReference = completed['reference']?.toString();
        if (completed['ready'] != true || completedReference == null) {
          throw const R2MediaException('R2 upload could not be finalized.');
        }
        return completedReference;
      } catch (e) {
        lastError = e;
        if (attempt < maxRetries) {
          onProgress?.call(0.25 + (attempt * 0.15), MediaUploadStage.uploading);
          await Future<void>.delayed(
            Duration(milliseconds: 500 * (attempt + 1)),
          );
        }
      }
    }
    throw lastError ?? const R2MediaException('R2 media upload failed.');
  }

  Future<String> uploadBinaryIfMissing({
    required String purpose,
    required String idempotencyKey,
    required Uint8List bytes,
    required String contentType,
    void Function(double progress, MediaUploadStage stage)? onProgress,
  }) async {
    return uploadBinaryWithRetry(
      purpose: purpose,
      idempotencyKey: idempotencyKey,
      bytes: bytes,
      contentType: contentType,
      onProgress: onProgress,
    );
  }

  Future<void> _putR2Object(
    Uri url,
    Uint8List bytes,
    String contentType, {
    void Function(double progress, MediaUploadStage stage)? onProgress,
  }) async {
    final testUploader = _objectUploader;
    if (testUploader != null) {
      await testUploader(url, bytes, contentType);
      onProgress?.call(0.75, MediaUploadStage.uploading);
      return;
    }
    final client = HttpClient();
    try {
      final request = await client.putUrl(url).timeout(uploadTimeout);
      request.headers.set(HttpHeaders.contentTypeHeader, contentType);
      request.contentLength = bytes.length;
      request.add(bytes);
      final response = await request.close().timeout(uploadTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        await response.drain<void>();
        throw R2MediaException(
          response.statusCode == 403
              ? 'R2 upload authorization expired. Please retry.'
              : 'R2 upload failed with status ${response.statusCode}.',
        );
      }
      onProgress?.call(0.75, MediaUploadStage.uploading);
    } on SocketException {
      throw const R2MediaException('Network error while uploading to R2.');
    } on TimeoutException {
      throw const R2MediaException('R2 upload timed out. Please retry.');
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _invokeR2Function(
    Map<String, dynamic> body,
  ) async {
    final testInvoker = _functionInvoker;
    if (testInvoker != null) return testInvoker(body);

    final response = await Supabase.instance.client.functions.invoke(
      'r2-media',
      body: body,
    );
    if (response.data is! Map) {
      throw const R2MediaException(
        'R2 media service returned an invalid response.',
      );
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    if (response.status < 200 || response.status >= 300) {
      throw R2MediaException(
        data['error']?.toString() ?? 'R2 media request failed.',
      );
    }
    return data;
  }

  static bool _isUuid(String value) => RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  ).hasMatch(value);

  static bool _isR2Url(Uri uri) =>
      uri.scheme == 'https' &&
      uri.host.toLowerCase().endsWith('.r2.cloudflarestorage.com');

  Future<void> removeObjectQuietly({required String reference}) async {
    try {
      await deleteObject(reference: reference);
    } catch (e) {
      debugPrint('Could not remove R2 media object: $e');
    }
  }

  Future<void> deleteObject({required String reference}) async {
    final parsed = _parseStorageReference(reference.trim());
    if (parsed == null || !parsed.isR2) {
      throw const R2MediaException(
        'Only valid R2 media references can be deleted.',
      );
    }
    final response = await _invokeR2Function({
      'action': 'delete',
      'mediaId': parsed.mediaId,
    });
    if (response['success'] != true) {
      throw const R2MediaException(
        'R2 media object could not be deleted. Please retry.',
      );
    }
  }

  Future<({int processed, int pending})> cleanupConversationAttachments({
    required String conversationId,
  }) async {
    if (!_isUuid(conversationId)) {
      throw ArgumentError.value(
        conversationId,
        'conversationId',
        'Must be a UUID.',
      );
    }
    final response = await _invokeR2Function({
      'action': 'cleanup-chat-media',
      'conversationId': conversationId,
    });
    if (response['success'] != true) {
      throw const R2MediaException('Chat attachments could not be cleaned up.');
    }
    final processed = response['processed'];
    final pending = response['pending'];
    if (processed is! int || processed < 0 || pending is! int || pending < 0) {
      throw const R2MediaException(
        'Chat media cleanup returned an invalid response.',
      );
    }
    return (processed: processed, pending: pending);
  }

  /// Classifies a storage/database/network exception into a safe, actionable
  /// user-facing message without exposing tokens, URLs, or internal SQL.
  static String classifyError(Object error) {
    if (error is R2MediaException) return error.message;
    if (error is TimeoutException) {
      return 'Upload timed out. Check your connection and retry.';
    }
    if (error is StateError) {
      return error.message;
    }
    if (error is StorageException) {
      final msg = error.message.toLowerCase();
      final status = error.statusCode;
      if (status == '401' ||
          status == '403' ||
          msg.contains('row-level security') ||
          msg.contains('unauthorized') ||
          msg.contains('permission')) {
        return 'Permission denied. Please sign in and verify access.';
      }
      if (status == '413' ||
          msg.contains('too large') ||
          msg.contains('size')) {
        return 'File exceeds the maximum allowed size.';
      }
      if (status == '415' || msg.contains('mime')) {
        return 'Unsupported media format.';
      }
      return 'Storage upload failed. Please retry.';
    }
    if (error is PostgrestException) {
      return 'Could not save to server. Tap Retry to try again.';
    }
    final raw = error.toString().toLowerCase();
    if (raw.contains('socketexception') ||
        raw.contains('failed host lookup') ||
        raw.contains('network')) {
      return 'Network error. Check your internet connection.';
    }
    return 'Could not complete media upload. Please retry.';
  }

  void invalidateSignedUrl(String source) {
    _signedUrlCache.remove(source.trim());
  }

  Future<void> prefetchPlaybackUrls(
    Iterable<String> sources, {
    int maxCount = 12,
  }) async {
    final batch = <Future<String>>[];
    for (final raw in sources) {
      if (batch.length >= maxCount) break;
      final s = raw.trim();
      if (s.isEmpty) continue;
      if (_parseStorageReference(s) == null) continue;
      batch.add(resolvePlaybackUrl(s).catchError((_) => ''));
    }
    if (batch.isNotEmpty) {
      await Future.wait(batch);
    }
  }

  Future<String> resolvePlaybackUrl(String source) async {
    final trimmedSource = source.trim();
    final reference = _parseStorageReference(trimmedSource);
    if (reference == null) return trimmedSource;
    if (!reference.isR2 &&
        trimmedSource.contains('/storage/v1/object/public/')) {
      return trimmedSource;
    }

    final cached = _signedUrlCache[trimmedSource];
    if (cached != null && DateTime.now().isBefore(cached.expiresAt)) {
      return cached.url;
    }

    final inFlight = _inFlightUrlResolutions[trimmedSource];
    if (inFlight != null) return inFlight;

    final future = _resolveSignedUrlUncached(trimmedSource)
        .then((resolved) {
          _signedUrlCache[trimmedSource] = (
            url: resolved,
            expiresAt: DateTime.now().add(
              reference.isR2 ? _r2SignedUrlCacheTtl : _legacySignedUrlCacheTtl,
            ),
          );
          return resolved;
        })
        .whenComplete(() {
          _inFlightUrlResolutions.remove(trimmedSource);
        });

    _inFlightUrlResolutions[trimmedSource] = future;
    return future;
  }

  Future<String> _resolveSignedUrlUncached(String trimmedSource) async {
    final reference = _parseStorageReference(trimmedSource);
    if (reference == null) return trimmedSource;
    if (!reference.isR2) {
      final bucket = reference.bucket;
      final path = reference.path;
      if (bucket != null && path != null) {
        final testResolver = _legacyStorageUrlResolver;
        if (testResolver != null) return testResolver(bucket, path);
        return await Supabase.instance.client.storage
            .from(bucket)
            .createSignedUrl(path, 3600);
      }
      return trimmedSource;
    }
    final response = await _invokeR2Function({
      'action': 'sign-read',
      'mediaId': reference.mediaId,
    });
    final url = response['url']?.toString();
    final parsedUrl = url == null ? null : Uri.tryParse(url);
    if (parsedUrl == null || !_isR2Url(parsedUrl)) {
      throw const R2MediaException('R2 did not return a secure playback URL.');
    }
    return parsedUrl.toString();
  }

  Future<VideoPlayerController> refreshVideoController({
    required String source,
    required VideoPlayerController current,
  }) async {
    if (_parseStorageReference(source.trim())?.isR2 == true) {
      invalidateSignedUrl(source);
    }
    final playbackUrl = await resolvePlaybackUrl(source);
    final position = current.value.position;
    final wasPlaying = current.value.isPlaying;
    final shouldLoop = current.value.isLooping;
    final volume = current.value.volume;
    final refreshed = VideoPlayerController.networkUrl(Uri.parse(playbackUrl));

    try {
      await refreshed.initialize();
      await refreshed.setLooping(shouldLoop);
      await refreshed.setVolume(volume);
      final duration = refreshed.value.duration;
      final safePosition = position < duration ? position : Duration.zero;
      if (safePosition > Duration.zero) {
        await refreshed.seekTo(safePosition);
      }
      if (wasPlaying) await refreshed.play();
      return refreshed;
    } catch (_) {
      await refreshed.dispose();
      rethrow;
    }
  }

  _StorageReference? _parseStorageReference(String source) {
    final uri = Uri.tryParse(source);
    if (uri == null) return null;

    if (uri.scheme == 'r2') {
      final segments = uri.pathSegments;
      if (segments.length == 1 &&
          _isUuid(uri.host) &&
          _isUuid(segments.single)) {
        return _StorageReference(
          source: source,
          mediaId: segments.single,
          ownerId: uri.host,
          isR2: true,
        );
      }
      return null;
    }

    if (uri.scheme == 'vyom-private') {
      final bucket = uri.host;
      final path = uri.pathSegments.join('/');
      if (_storageBuckets.contains(bucket) && path.isNotEmpty) {
        return _StorageReference(
          source: source,
          mediaId: '',
          ownerId: _ownerId(bucket, path),
          isR2: false,
          bucket: bucket,
          path: path,
        );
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
    if (!_storageBuckets.contains(bucket)) return null;
    final path = segments.skip(objectIndex + 3).join('/');
    if (path.isEmpty) return null;
    return _StorageReference(
      source: source,
      mediaId: '',
      ownerId: _ownerId(bucket, path),
      isR2: false,
      bucket: bucket,
      path: path,
    );
  }

  String? _ownerId(String bucket, String path) {
    final segments = path.split('/');
    if ((bucket == 'profile-photos' || bucket == 'chat-media') &&
        segments.length > 2 &&
        segments.first == 'chat') {
      return segments[2];
    }
    if (bucket == 'photos' &&
        segments.length > 1 &&
        segments.first == 'reels') {
      return segments[1];
    }
    return segments.first.isEmpty ? null : segments.first;
  }
}

class _StorageReference {
  const _StorageReference({
    required this.source,
    required this.mediaId,
    required this.ownerId,
    required this.isR2,
    this.bucket,
    this.path,
  });

  final String source;
  final String mediaId;
  final String? ownerId;
  final bool isR2;
  final String? bucket;
  final String? path;
}
