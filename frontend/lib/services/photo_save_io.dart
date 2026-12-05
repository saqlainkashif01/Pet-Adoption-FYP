import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

bool get supported => true;

Future<String?> savePhoto(Uint8List bytes, String filename, String mime) async {
  Directory? directory;
  try {
    directory = await getDownloadsDirectory();
  } catch (_) {}
  try {
    directory ??= await getApplicationDocumentsDirectory();
  } catch (_) {}
  if (directory == null) {
    throw StateError('Could not locate storage folder on device.');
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
