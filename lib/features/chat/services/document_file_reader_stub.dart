import 'dart:typed_data';

Future<Uint8List> readDocumentFilePath(
  String path, {
  required int maxBytes,
}) async => throw UnsupportedError(
  'Local file paths are unavailable on this platform.',
);
