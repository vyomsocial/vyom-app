import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/storage_media_service.dart';

void main() {
  const ownerId = '11111111-1111-4111-8111-111111111111';
  const mediaId = '22222222-2222-4222-8222-222222222222';
  final jpegBytes = Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);

  group('StorageMediaService R2 upload, read, delete & authorization', () {
    test('uploads via init-upload -> PUT -> complete-upload with stable r2:// reference', () async {
      final calls = <String>[];
      Uri? putUrl;
      String? putContentType;

      final service = StorageMediaService.forTesting(
        (body) async {
          final action = body['action'] as String;
          calls.add(action);
          if (action == 'init-upload') {
            return {
              'reference': 'r2://$ownerId/$mediaId',
              'mediaId': mediaId,
              'uploadUrl':
                  'https://acc.r2.cloudflarestorage.com/vyom-private-media/users/$ownerId/profile_avatar/$mediaId.jpg?X-Amz-Expires=300',
              'alreadyUploaded': false,
            };
          }
          if (action == 'complete-upload') {
            return {
              'reference': 'r2://$ownerId/$mediaId',
              'mediaId': mediaId,
              'ready': true,
            };
          }
          throw StateError('Unexpected action $action');
        },
        objectUploader: (url, bytes, contentType) async {
          putUrl = url;
          putContentType = contentType;
        },
      );

      final reference = await service.uploadBinaryWithRetry(
        purpose: 'profile_avatar',
        bytes: jpegBytes,
        contentType: 'image/jpeg',
      );

      expect(calls, ['init-upload', 'complete-upload']);
      expect(putUrl.toString(), contains('vyom-private-media'));
      expect(putContentType, 'image/jpeg');
      expect(reference, 'r2://$ownerId/$mediaId');
    });

    test('resolves private r2:// reference via sign-read and rejects unauthorized 403', () async {
      var signReadCount = 0;
      final service = StorageMediaService.forTesting((body) async {
        signReadCount++;
        expect(body['action'], 'sign-read');
        expect(body['mediaId'], mediaId);
        return {
          'url':
              'https://acc.r2.cloudflarestorage.com/vyom-private-media/users/$ownerId/verification/$mediaId.mp4?X-Amz-Expires=60',
        };
      });

      final signedUrl = await service.resolvePlaybackUrl(
        'r2://$ownerId/$mediaId',
      );
      expect(signedUrl, contains('vyom-private-media'));
      expect(signedUrl, isNot(contains('cdn.mygopal.in')));
      expect(signReadCount, 1);

      // Cached within TTL
      final cachedUrl = await service.resolvePlaybackUrl(
        'r2://$ownerId/$mediaId',
      );
      expect(cachedUrl, signedUrl);
      expect(signReadCount, 1);

      // Invalidate forces refresh
      service.invalidateSignedUrl('r2://$ownerId/$mediaId');
      await service.resolvePlaybackUrl('r2://$ownerId/$mediaId');
      expect(signReadCount, 2);

      final forbiddenService = StorageMediaService.forTesting((_) async {
        throw const R2MediaException('Media access denied');
      });
      await expectLater(
        () => forbiddenService.resolvePlaybackUrl('r2://$ownerId/$mediaId'),
        throwsA(isA<R2MediaException>()),
      );
    });

    test('rejects invalid MIME types and oversized uploads client-side', () {
      final badMime = StorageMediaService.validateMedia(
        bytes: jpegBytes,
        bucket: 'avatars',
        rawPathOrExt: 'script.exe',
      );
      expect(badMime.isValid, isFalse);

      final oversized = StorageMediaService.validateMedia(
        bytes: Uint8List(StorageMediaService.photosBucketMaxBytes + 1),
        bucket: 'avatars',
        rawPathOrExt: 'big.jpg',
      );
      expect(oversized.isValid, isFalse);
    });

    test(
      'deletes R2 media idempotently and rejects non-r2 references',
      () async {
        final deletedIds = <String>[];
        final service = StorageMediaService.forTesting((body) async {
          expect(body['action'], 'delete');
          deletedIds.add(body['mediaId'] as String);
          return {'success': true};
        });

        await service.deleteObject(reference: 'r2://$ownerId/$mediaId');
        await service.deleteObject(reference: 'r2://$ownerId/$mediaId');
        expect(deletedIds, [mediaId, mediaId]);

        await expectLater(
          () => service.deleteObject(
            reference: 'https://cdn.mygopal.in/instagram/test/000.jpg',
          ),
          throwsA(isA<R2MediaException>()),
        );
      },
    );
  });
}
