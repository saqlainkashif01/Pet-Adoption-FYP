import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:petadoption/helpers/animals.dart';
import 'package:petadoption/helpers/error_handler.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

IDialogService get _dialogService => locator<IDialogService>();

class ImageProcessor {
  static const String tag = "ImageProcessor";
  static const int _maxLoadAttempts = 3;
  static const Duration _retryDelay = Duration(seconds: 1);
  static const Duration _releaseModeDelay = Duration(milliseconds: 500);

  Interpreter? _interpreter;
  bool _isModelLoaded = false;
  bool _isLoading = false;
  int _loadAttempts = 0;

  final List<Completer<void>> _loadWaiters = [];

  Future<void> init() async {
    WidgetsFlutterBinding.ensureInitialized();
    if (!Platform.isWindows) {
      await _loadModelWithRetry();
    }
  }

  Future<void> _loadModelWithRetry() async {
    if (_isModelLoaded) return;
    if (_isLoading) {
      final completer = Completer<void>();
      _loadWaiters.add(completer);
      await completer.future;
      return;
    }

    _isLoading = true;
    _loadAttempts = 0;

    while (_loadAttempts < _maxLoadAttempts && !_isModelLoaded) {
      _loadAttempts++;
      try {
        if (!kDebugMode) {
          await Future.delayed(_releaseModeDelay);
        }

        await loadModel();
        _isModelLoaded = true;
        debugPrint("✅ Model loaded successfully (attempt $_loadAttempts)");

        for (var waiter in _loadWaiters) {
          if (!waiter.isCompleted) waiter.complete();
        }
      } catch (e, s) {
        printError(tag: tag, error: e.toString(), stack: s.toString());
        debugPrint("❌ Model load attempt $_loadAttempts failed: $e");

        if (_loadAttempts < _maxLoadAttempts) {
          await Future.delayed(_retryDelay);
        } else {
          debugPrint(
              'Image classification unavailable; manual animal selection remains available.');
        }
      }
    }

    _isLoading = false;
    for (final waiter in _loadWaiters) {
      if (!waiter.isCompleted) waiter.complete();
    }
    _loadWaiters.clear();
  }

  Future<void> loadModel() async {
    try {
      _interpreter?.close();
      _interpreter = null;

      final model = await _loadModelAsset();

      // Interpreter.fromBuffer is synchronous, not async
      _interpreter = Interpreter.fromBuffer(model);

      await _verifyInterpreter();
    } catch (e, s) {
      printError(tag: tag, error: e.toString(), stack: s.toString());
      rethrow;
    }
  }

  Future<Uint8List> _loadModelAsset() async {
    try {
      final byteData =
          await rootBundle.load('assets/models/pet_adoption_classifier.tflite');
      return byteData.buffer
          .asUint8List(byteData.offsetInBytes, byteData.lengthInBytes);
    } catch (e, s) {
      printError(
        tag: tag,
        error: "Asset load failed: ${e.toString()}",
        stack: s.toString(),
      );
      return Uint8List(0);
    }
  }

  Future<void> _verifyInterpreter() async {
    try {
      final inputs = _interpreter?.getInputTensors();
      if (inputs == null || inputs.isEmpty) {
        throw Exception("Invalid model - no input tensors");
      }
      debugPrint("✅ Model verified successfully");
    } catch (e, s) {
      printError(
        tag: tag,
        error: "Model verification failed: ${e.toString()}",
        stack: s.toString(),
      );
      _interpreter?.close();
      _interpreter = null;
      _isModelLoaded = false;
      throw Exception("Model verification failed");
    }
  }

  Future<Uint8List?> _preprocessImage(File imageFile) async {
    try {
      Uint8List imageBytes = await imageFile.readAsBytes();
      img.Image? decodedImage = img.decodeImage(imageBytes);

      if (decodedImage == null) {
        debugPrint("❌ Error decoding image.");
        return null;
      }

      // Resize image to 224x224
      img.Image resizedImage =
          img.copyResize(decodedImage, width: 224, height: 224);

      // Convert to Uint8List (RGB format)
      Uint8List inputImage = Uint8List(224 * 224 * 3);
      int index = 0;

      for (int y = 0; y < 224; y++) {
        for (int x = 0; x < 224; x++) {
          final pixel = resizedImage.getPixel(x, y);
          // Convert num to int using .toInt()
          inputImage[index++] = pixel.r.toInt();
          inputImage[index++] = pixel.g.toInt();
          inputImage[index++] = pixel.b.toInt();
        }
      }

      return inputImage;
    } catch (e, s) {
      printError(tag: tag, error: e.toString(), stack: s.toString());
      debugPrint("❌ Error processing image: $e");
      return null;
    }
  }

  Future<List<Map<String, String>>> runModel(File imageFile) async {
    try {
      if (!_isModelLoaded) {
        await _loadModelWithRetry();
        if (!_isModelLoaded) {
          debugPrint("Model not loaded, skipping inference");
          _dialogService.showBeautifulToast(
              'Image classification is unavailable. Please choose the animal and breed manually.');
          return [];
        }
      }

      Uint8List? inputImage = await _preprocessImage(imageFile);
      if (inputImage == null) {
        debugPrint("❌ Error: Preprocessed image is null.");
        return [];
      }

      // Reshape input to [1, 224, 224, 3]
      var input = inputImage.reshape([1, 224, 224, 3]);
      var output = List.filled(1 * 36, 0).reshape([1, 36]);

      // Run inference (synchronous)
      _interpreter?.run(input, output);

      // Convert to double for proper confidence calculation
      List<double> predictions =
          output[0].map((e) => (e as num).toDouble()).toList();

      List<int> sortedIndices = List.generate(predictions.length, (i) => i)
        ..sort((a, b) => predictions[b].compareTo(predictions[a]));

      List<Map<String, String>> top5 = sortedIndices.take(5).map((index) {
        double confidence = predictions[index] * 100;
        return {
          "Animal": animalsclassifiers[index],
          "Confidence": "${confidence.toStringAsFixed(2)}%"
        };
      }).toList();

      StringBuffer result = StringBuffer("🔍 Top 5 Predictions:\n");
      for (var entry in top5) {
        result.write("${entry['Animal']}: ${entry['Confidence']}\n");
      }

      await _dialogService.showSuccess(text: result.toString());

      return top5;
    } catch (e, s) {
      printError(tag: tag, error: e.toString(), stack: s.toString());
      debugPrint("❌ Error running model: $e");
      return [];
    }
  }
}
