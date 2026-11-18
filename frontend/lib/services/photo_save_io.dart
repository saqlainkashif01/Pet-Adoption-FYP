import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

bool get supported =>
    Platform.isWindows || Platform.isMacOS || Platform.isLinux;
Future<String?> savePhoto(Uint8List bytes, String filename, String mime) async {
  if (!supported) throw StateError('Photo downloads are available on desktop.');
  final directory = await getDownloadsDirectory();
  if (directory == null) {
    throw StateError('Could not locate your Downloads folder.');
  }
  await directory.create(recursive: true);
  var file = File(path.join(directory.path, filename));
  var number = 1;
  while (await file.exists()) {
    file = File(path.join(directory.path,
        '${path.basenameWithoutExtension(filename)}-${number++}${path.extension(filename)}'));
  }
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
