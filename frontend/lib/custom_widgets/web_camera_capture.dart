import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'web_camera_stub.dart'
    if (dart.library.html) 'web_camera_web.dart' as platform;

Future<XFile?> showWebCameraCaptureDialog(BuildContext context) =>
    platform.captureWebCamera(context);
