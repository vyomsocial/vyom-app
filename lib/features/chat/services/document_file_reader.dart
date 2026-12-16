import 'dart:typed_data';

import 'document_file_reader_stub.dart'
    if (dart.library.io) 'document_file_reader_io.dart'
    as platform_reader;

Future<Uint8List> readDocumentFilePath(String path, {required int maxBytes}) =>
    platform_reader.readDocumentFilePath(path, maxBytes: maxBytes);
