import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import 'document_file_reader.dart';

const chatDocumentMaxBytes = 25 * 1024 * 1024;

bool isDocumentPickerCancelled(FilePickerResult? result) =>
    result == null || result.files.isEmpty;

Future<Uint8List> readPickedDocumentBytes(PlatformFile file) async {
  if (file.size > chatDocumentMaxBytes) {
    throw StateError('File is too large. Maximum allowed size is 25 MB.');
  }

  final bytes = file.bytes;
  if (bytes != null) {
    if (bytes.length > chatDocumentMaxBytes) {
      throw StateError('File is too large. Maximum allowed size is 25 MB.');
    }
    return bytes;
  }

  if (!kIsWeb) {
    final path = file.path;
    if (path != null && path.trim().isNotEmpty) {
      try {
        return await readDocumentFilePath(path, maxBytes: chatDocumentMaxBytes);
      } on StateError {
        rethrow;
      } catch (_) {
        throw StateError(
          'Could not read the selected document. Check file access and try again.',
        );
      }
    }
  }

  final readStream = file.readStream;
  if (readStream != null) {
    final builder = BytesBuilder(copy: false);
    var totalBytes = 0;
    await for (final chunk in readStream) {
      totalBytes += chunk.length;
      if (totalBytes > chatDocumentMaxBytes) {
        throw StateError('File is too large. Maximum allowed size is 25 MB.');
      }
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  throw StateError(
    'Could not read the selected document. Choose an accessible local PDF and try again.',
  );
}
