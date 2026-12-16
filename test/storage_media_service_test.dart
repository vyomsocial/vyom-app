import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/storage_media_service.dart';

void main() {
  group('StorageMediaService', () {
    test('resolves R2 references through the authorized media function', () async {
      final actions = <String>[];
      final service = StorageMediaService.forTesting((body) async {
        actions.add(body['action']! as String);
        return {
          'url':
              'https://account.r2.cloudflarestorage.com/signed?token=${actions.length}',
        };
      });

      const reference =
          'r2://00000000-0000-0000-0000-000000000101/00000000-0000-0000-0000-000000000201';
      final first = await service.resolvePlaybackUrl(reference);
      final second = await service.resolvePlaybackUrl(reference);

      expect(first, isNot(second));
      expect(actions, ['sign-read', 'sign-read']);
      expect(
        service.ownerIdForReference(reference),
        '00000000-0000-0000-0000-000000000101',
      );
      expect(service.isProtectedReference(reference), isTrue);
    });

    test('never falls back to Supabase Storage for legacy media', () async {
      var invocationCount = 0;
      final service = StorageMediaService.forTesting((_) async {
        invocationCount++;
        return {'url': 'unexpected'};
      });

      await expectLater(
        service.resolvePlaybackUrl(
          'vyom-private://private-profile-media/user-1/gallery/photo.webp',
        ),
        throwsA(isA<R2MediaException>()),
      );
      await expectLater(
        service.resolvePlaybackUrl(
          'https://storage.example.test/storage/v1/object/sign/photos/user-1/photo.jpg',
        ),
        throwsA(isA<R2MediaException>()),
      );
      expect(invocationCount, 0);
    });

    test(
      'uploads to the signed R2 URL and finalizes an idempotent asset',
      () async {
        final calls = <Map<String, dynamic>>[];
        var putCount = 0;
        final service = StorageMediaService.forTesting(
          (body) async {
            calls.add(body);
            if (body['action'] == 'init-upload') {
              return {
                'mediaId': '00000000-0000-0000-0000-000000000201',
                'reference': 'r2://00000000-0000-0000-0000-000000000101/00000000-0000-0000-0000-000000000201',
                'uploadUrl': 'https://account.r2.cloudflarestorage.com/upload',
                'alreadyUploaded': false,
              };
            }
            return {
              'ready': true,
              'reference': 'r2://00000000-0000-0000-0000-000000000101/00000000-0000-0000-0000-000000000201',
            };
          },
          objectUploader: (url, bytes, contentType) async {
            expect(url.scheme, 'https');
            expect(bytes, [1, 2, 3]);
            expect(contentType, 'image/jpeg');
            putCount++;
          },
        );

        final reference = await service.uploadBinaryWithRetry(
          purpose: 'profile_avatar',
          idempotencyKey: '00000000-0000-0000-0000-000000000201',
          bytes: Uint8List.fromList([1, 2, 3]),
          contentType: 'image/jpeg',
          maxRetries: 0,
        );

        expect(reference, startsWith('r2://'));
        expect(calls.map((call) => call['action']), [
          'init-upload',
          'complete-upload',
        ]);
        expect(putCount, 1);
      },
    );

    test('notifies active media listeners when a user is blocked', () async {
      final service = StorageMediaService.instance;
      final receivedBlock = expectLater(
        service.blockedUsers,
        emits('blocked-user'),
      );

      service.notifyUserBlocked('blocked-user');

      await receivedBlock;
    });

    test(
      'retries queued chat attachment cleanup through the media function',
      () async {
        Map<String, dynamic>? request;
        final service = StorageMediaService.forTesting((body) async {
          request = body;
          return {'success': true, 'processed': 2, 'pending': 0};
        });

        final processed = await service.cleanupConversationAttachments(
          conversationId: '00000000-0000-0000-0000-000000000301',
        );

        expect(processed, (processed: 2, pending: 0));
        expect(request, {
          'action': 'cleanup-chat-media',
          'conversationId': '00000000-0000-0000-0000-000000000301',
        });
      },
    );

    test(
      'rejects invalid conversation IDs before requesting R2 cleanup',
      () async {
        var invoked = false;
        final service = StorageMediaService.forTesting((_) async {
          invoked = true;
          return {'success': true, 'processed': 0, 'pending': 0};
        });

        await expectLater(
          service.cleanupConversationAttachments(conversationId: 'not-a-uuid'),
          throwsArgumentError,
        );
        expect(invoked, isFalse);
      },
    );

    test('detects accurate MIME types for images, videos, and PDFs', () {
      expect(StorageMediaService.detectMimeType('photo.jpg'), 'image/jpeg');
      expect(StorageMediaService.detectMimeType('photo.JPEG'), 'image/jpeg');
      expect(StorageMediaService.detectMimeType('avatar.png'), 'image/png');
      expect(StorageMediaService.detectMimeType('banner.webp'), 'image/webp');
      expect(StorageMediaService.detectMimeType('reel.mp4'), 'video/mp4');
      expect(StorageMediaService.detectMimeType('clip.mov'), 'video/quicktime');
      expect(StorageMediaService.detectMimeType('clip.m4v'), 'video/x-m4v');
      expect(
        StorageMediaService.detectMimeType('contract.pdf'),
        'application/pdf',
      );
      expect(StorageMediaService.detectMimeType('script.exe'), isNull);
    });

    test('validates file size, empty bytes, and bucket MIME allowlists', () {
      final small = Uint8List.fromList([1, 2, 3, 4]);
      final validPdf = Uint8List.fromList(
        '%PDF-1.7\n1 0 obj\n<<>>\nendobj\n%%EOF'.codeUnits,
      );
      expect(
        StorageMediaService.validateMedia(
          bytes: Uint8List(0),
          bucket: 'chat-media',
          rawPathOrExt: 'a.jpg',
        ).isValid,
        isFalse,
      );
      expect(
        StorageMediaService.validateMedia(
          bytes: validPdf,
          bucket: 'chat-media',
          rawPathOrExt: 'doc.pdf',
          fallbackKind: MediaKind.document,
        ).isValid,
        isTrue,
      );
      expect(
        StorageMediaService.validateMedia(
          bytes: small,
          bucket: 'photos',
          rawPathOrExt: 'doc.pdf',
        ).isValid,
        isFalse,
      );
      expect(
        StorageMediaService.validateMedia(
          bytes: small,
          bucket: 'photos',
          rawPathOrExt: 'clip.mov',
          fallbackKind: MediaKind.video,
        ).mimeType,
        'video/quicktime',
      );
    });

    test(
      'chat media requires a supported extension and matching signature',
      () {
        final validPdf = Uint8List.fromList(
          '%PDF-1.7\n1 0 obj\n<<>>\nendobj\n%%EOF'.codeUnits,
        );
        final jpeg = Uint8List.fromList([0xff, 0xd8, 0xff, 0xd9]);

        expect(
          StorageMediaService.validateMedia(
            bytes: validPdf,
            bucket: 'chat-media',
            rawPathOrExt: 'statement.pdf',
            fallbackKind: MediaKind.document,
          ).isValid,
          isTrue,
        );
        expect(
          StorageMediaService.validateMedia(
            bytes: Uint8List.fromList('%PDF-1.7'.codeUnits),
            bucket: 'chat-media',
            rawPathOrExt: 'truncated.pdf',
            fallbackKind: MediaKind.document,
          ).isValid,
          isFalse,
        );
        expect(
          StorageMediaService.validateMedia(
            bytes: jpeg,
            bucket: 'chat-media',
            rawPathOrExt: 'not-a-pdf.pdf',
            fallbackKind: MediaKind.document,
          ).isValid,
          isFalse,
        );
        expect(
          StorageMediaService.validateMedia(
            bytes: validPdf,
            bucket: 'chat-media',
            rawPathOrExt: 'script.exe',
            fallbackKind: MediaKind.document,
          ).isValid,
          isFalse,
        );
        expect(
          StorageMediaService.validateMedia(
            bytes: jpeg,
            bucket: 'chat-media',
            rawPathOrExt: 'image.jpg',
          ).isValid,
          isTrue,
        );
      },
    );

    test('rejects chat documents larger than the private bucket limit', () {
      final oversized = Uint8List(
        StorageMediaService.chatMediaBucketMaxBytes + 1,
      );
      final result = StorageMediaService.validateMedia(
        bytes: oversized,
        bucket: 'chat-media',
        rawPathOrExt: 'large.pdf',
        fallbackKind: MediaKind.document,
      );

      expect(result.isValid, isFalse);
      expect(result.errorMessage, contains('too large'));
    });

    test('sanitizes filenames against path traversal', () {
      expect(
        StorageMediaService.sanitizeFileName('../../etc/passwd'),
        'passwd',
      );
      expect(
        StorageMediaService.sanitizeFileName(r'C:\Users\test\my photo!.png'),
        'my_photo_.png',
      );
    });
  });
}
