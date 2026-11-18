import 'dart:typed_data';

bool get supported => false;
Future<String?> savePhoto(Uint8List bytes, String filename, String mime) =>
    throw UnsupportedError('Photo downloads are available on desktop.');
