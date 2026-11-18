// Native TensorFlow Lite uses dart:ffi, which cannot be compiled for browsers.
export 'image_processor_web.dart'
    if (dart.library.io) 'image_processor_native.dart';
