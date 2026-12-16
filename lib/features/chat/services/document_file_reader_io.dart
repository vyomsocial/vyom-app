import 'dart:io';
import 'dart:typed_data';

Future<Uint8List> readDocumentFilePath(
  String path, {
  required int maxBytes,
}) async {
  final file = File(path);
  if (!await file.exists()) {
    throw StateError(
      'The selected document is no longer available. Choose it again.',
    );
  }

  final initialLength = await file.length();
  if (initialLength > maxBytes) {
    throw StateError('File is too large. Maximum allowed size is 25 MB.');
  }

  final builder = BytesBuilder(copy: false);
  var totalBytes = 0;
  await for (final chunk in file.openRead()) {
    totalBytes += chunk.length;
    if (totalBytes > maxBytes) {
      throw StateError('File is too large. Maximum allowed size is 25 MB.');
    }
    builder.add(chunk);
  }
  return builder.takeBytes();
}
