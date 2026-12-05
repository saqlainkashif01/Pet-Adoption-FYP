import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../helpers/constants.dart';
import '../models/response_models/pet_response.dart';
import 'photo_save_unsupported.dart'
    if (dart.library.html) 'photo_save_web.dart'
    if (dart.library.io) 'photo_save_io.dart' as platform;

bool get supportsPetPhotoDownload => platform.supported;

/// Download any pet image from a URL or relative path, saving it to disk or triggering
/// browser download on web. Shows user-friendly SnackBars when BuildContext is provided.
Future<String?> downloadPetImage(
  String imageUrl,
  String petName, {
  BuildContext? context,
}) async {
  final trimmed = imageUrl.trim();
  if (trimmed.isEmpty) {
    if (context != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No image provided to download.'),
          backgroundColor: Color(0xFF522501),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    throw StateError('No image provided to download.');
  }

  // Resolve relative URLs (/uploads/... or relative paths) against ApiConfig.baseUrl
  String resolvedUrl = trimmed;
  if (!resolvedUrl.startsWith('http://') && !resolvedUrl.startsWith('https://')) {
    final base = ApiConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final cleanPath = resolvedUrl.replaceFirst(RegExp(r'^/+'), '');
    resolvedUrl = '$base/$cleanPath';
  }

  final uri = Uri.tryParse(resolvedUrl);
  if (uri == null) {
    if (context != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid image URL.'),
          backgroundColor: Color(0xFF522501),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    throw StateError('Invalid image URL.');
  }

  try {
    final response = await http.get(uri).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw StateError('Could not download image (HTTP ${response.statusCode}).');
    }

    final mime = (response.headers['content-type'] ?? '')
        .split(';')
        .first
        .trim()
        .toLowerCase();
    const extensions = {
      'image/jpeg': 'jpg',
      'image/jpg': 'jpg',
      'image/png': 'png',
      'image/webp': 'webp',
      'image/gif': 'gif',
    };
    var extension = extensions[mime];
    if (extension == null) {
      final p = uri.path.toLowerCase();
      if (p.endsWith('.png')) {
        extension = 'png';
      } else if (p.endsWith('.webp')) {
        extension = 'webp';
      } else if (p.endsWith('.gif')) {
        extension = 'gif';
      } else {
        extension = 'jpg';
      }
    }

    final sanitized = petName
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final baseName = sanitized.isEmpty ? 'pet' : sanitized;
    final filename = '${baseName}_petmatch.$extension';

    final savedPath = await platform.savePhoto(
      response.bodyBytes,
      filename,
      mime.isNotEmpty ? mime : 'image/jpeg',
    );

    if (context != null && context.mounted) {
      final message = (savedPath == null || kIsWeb)
          ? 'Image download started: $filename'
          : 'Image saved: ${savedPath.split(RegExp(r'[/\\]')).last}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline,
                  color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF522501),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    }

    return savedPath;
  } catch (error) {
    if (context != null && context.mounted) {
      final msg = error is StateError ? error.message : 'Download failed: $error';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  msg.toString(),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    rethrow;
  }
}

Future<String?> downloadPetPhoto(PetResponse pet) async {
  final image = pet.image?.trim();
  if (image == null || image.isEmpty) {
    throw StateError('This pet has no downloadable photo.');
  }
  return downloadPetImage(image, pet.name ?? 'pet');
}
