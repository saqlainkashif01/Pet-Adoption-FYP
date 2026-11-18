import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

// image_picker returns a browser blob URL on web and a file path on native.
ImageProvider localImageProvider(String path) =>
    kIsWeb ? NetworkImage(path) : FileImage(File(path));
