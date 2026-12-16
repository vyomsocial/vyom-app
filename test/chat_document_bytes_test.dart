import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/chat/services/chat_document_bytes.dart';

void main() {
  group('Chat document picker bytes', () {
    test('uses in-memory bytes when provided', () async {
      final bytes = Uint8List.fromList([1, 2, 3]);
      final file = PlatformFile(name: 'doc.pdf', size: 3, bytes: bytes);

      expect(await readPickedDocumentBytes(file), bytes);
    });

    test('reads a local path when bytes are null', () async {
      final directory = await Directory.systemTemp.createTemp('vyom-doc-');
      addTearDown(() => directory.delete(recursive: true));
      final path = '${directory.path}${Platform.pathSeparator}readable.pdf';
      final expected = Uint8List.fromList([4, 5, 6]);
      await File(path).writeAsBytes(expected);
      final file = PlatformFile(name: 'readable.pdf', size: 3, path: path);

      expect(await readPickedDocumentBytes(file), expected);
    });

    test('reports missing bytes and path clearly', () async {
      final file = PlatformFile(name: 'unreadable.pdf', size: 1);
      await expectLater(
        readPickedDocumentBytes(file),
        throwsA(isA<StateError>()),
      );
    });

    test('reports a missing local file', () async {
      final file = PlatformFile(
        name: 'missing.pdf',
        size: 3,
        path:
            '${Directory.systemTemp.path}${Platform.pathSeparator}missing-vyom.pdf',
      );
      await expectLater(
        readPickedDocumentBytes(file),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects oversized picker metadata before reading content', () async {
      final file = PlatformFile(
        name: 'large.pdf',
        size: chatDocumentMaxBytes + 1,
        path: '${Directory.systemTemp.path}${Platform.pathSeparator}unused.pdf',
      );
      await expectLater(
        readPickedDocumentBytes(file),
        throwsA(isA<StateError>()),
      );
    });

    test('picker cancellation does not become a read error', () {
      expect(isDocumentPickerCancelled(null), isTrue);
      expect(isDocumentPickerCancelled(FilePickerResult(const [])), isTrue);
      expect(
        isDocumentPickerCancelled(
          FilePickerResult([PlatformFile(name: 'doc.pdf', size: 0)]),
        ),
        isFalse,
      );
    });
  });
}
