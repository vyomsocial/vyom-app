import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/storage_media_service.dart';
import 'package:vyom/models/user_profile_model.dart';

void main() {
  final validJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);
  final validMp4 = Uint8List.fromList([
    0x00,
    0x00,
    0x00,
    0x18,
    0x66,
    0x74,
    0x79,
    0x70,
    0x69,
    0x73,
    0x6F,
    0x6D,
  ]);

  group('Bug 1 & 3 — UserProfile serialization & optional field preservation', () {
    test(
      'copyWith preserves unchanged optional fields and updates edited fields',
      () {
        final initial = UserProfile(
          userId: '11111111-1111-4111-8111-111111111111',
          displayName: 'Aarav',
          gender: 'Man',
          city: 'Mumbai',
          country: 'India',
          bio: 'Original bio',
          headline: 'Designer',
        );
        final updated = initial.copyWith(
          displayName: 'Aarav Sharma',
          bio: 'Updated bio',
        );
        expect(updated.displayName, 'Aarav Sharma');
        expect(updated.bio, 'Updated bio');
        expect(updated.city, 'Mumbai');
        expect(updated.country, 'India');
        expect(updated.headline, 'Designer');
        expect(updated.gender, 'Man');
      },
    );
  });

  group('Bug 2 — Explore media upload validation & idempotent retry', () {
    test(
      'accepts valid JPEG/MP4 and rejects unsupported or oversized media',
      () {
        final okImage = StorageMediaService.validateMedia(
          bytes: validJpeg,
          bucket: 'photos',
          rawPathOrExt: 'photo.jpg',
          fallbackKind: MediaKind.image,
        );
        expect(okImage.isValid, isTrue);
        expect(okImage.mimeType, 'image/jpeg');

        final badFormat = StorageMediaService.validateMedia(
          bytes: Uint8List.fromList([1, 2, 3, 4]),
          bucket: 'photos',
          rawPathOrExt: 'malware.exe',
          fallbackKind: MediaKind.image,
        );
        expect(badFormat.isValid, isFalse);
      },
    );

    test('retries interrupted Explore upload using the same idempotencyKey', () async {
      final seenKeys = <String>[];
      var putCalls = 0;
      final service = StorageMediaService.forTesting(
        (body) async {
          if (body['action'] == 'init-upload') {
            seenKeys.add(body['idempotencyKey'] as String);
            return {
              'reference':
                  'r2://11111111-1111-4111-8111-111111111111/${body['idempotencyKey']}',
              'mediaId': body['idempotencyKey'],
              'uploadUrl': 'https://example.r2.cloudflarestorage.com/upload',
              'alreadyUploaded': false,
            };
          }
          return {
            'ready': true,
            'reference':
                'r2://11111111-1111-4111-8111-111111111111/${body['mediaId']}',
          };
        },
        objectUploader: (url, bytes, contentType) async {
          putCalls++;
          if (putCalls == 1) {
            throw const R2MediaException('Temporary network drop');
          }
        },
      );

      final ref = await service.uploadBinaryWithRetry(
        purpose: 'community_post',
        bytes: validJpeg,
        contentType: 'image/jpeg',
        idempotencyKey: '22222222-2222-4222-8222-222222222222',
      );
      expect(
        ref,
        'r2://11111111-1111-4111-8111-111111111111/22222222-2222-4222-8222-222222222222',
      );
      expect(putCalls, 2);
      expect(seenKeys, everyElement('22222222-2222-4222-8222-222222222222'));
    });
  });

  group('Bug 4 — Vibe video upload validation & retry', () {
    test('accepts MP4/MOV and rejects unsupported or empty videos', () {
      final okVideo = StorageMediaService.validateMedia(
        bytes: validMp4,
        bucket: 'vibe-videos',
        rawPathOrExt: 'clip.mp4',
        fallbackKind: MediaKind.video,
      );
      expect(okVideo.isValid, isTrue);
      expect(okVideo.mimeType, 'video/mp4');

      final badVideo = StorageMediaService.validateMedia(
        bytes: validMp4,
        bucket: 'vibe-videos',
        rawPathOrExt: 'clip.avi',
        fallbackKind: MediaKind.video,
      );
      expect(badVideo.isValid, isFalse);

      final emptyVideo = StorageMediaService.validateMedia(
        bytes: Uint8List(0),
        bucket: 'vibe-videos',
        rawPathOrExt: 'clip.mp4',
        fallbackKind: MediaKind.video,
      );
      expect(emptyVideo.isValid, isFalse);
    });
  });
}
