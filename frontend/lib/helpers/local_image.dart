import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'constants.dart';

// image_picker returns a browser blob URL on web and a file path on native.
ImageProvider localImageProvider(String path) {
  final trimmed = path.trim();
  if (kIsWeb || trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return NetworkImage(trimmed);
  }
  if (trimmed.startsWith('/uploads/') || trimmed.startsWith('uploads/')) {
    final base = ApiConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final cleanPath = trimmed.replaceFirst(RegExp(r'^/+'), '');
    return NetworkImage('$base/$cleanPath');
  }
  return FileImage(File(trimmed));
}
