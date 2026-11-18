import 'package:http/http.dart' as http;
import '../models/response_models/pet_response.dart';
import 'photo_save_unsupported.dart'
    if (dart.library.html) 'photo_save_web.dart'
    if (dart.library.io) 'photo_save_io.dart' as platform;

bool get supportsPetPhotoDownload => platform.supported;

Future<String?> downloadPetPhoto(PetResponse pet) async {
  if (!pet.isAvailable) {
    throw StateError('This pet is no longer available. Refresh the list.');
  }
  final uri = Uri.tryParse(pet.image?.trim() ?? '');
  if (uri == null ||
      !['http', 'https'].contains(uri.scheme) ||
      uri.host.isEmpty) {
    throw StateError('This pet has no downloadable photo.');
  }
  final response = await http.get(uri).timeout(const Duration(seconds: 30));
  if (response.statusCode != 200) {
    throw StateError('Could not download the photo. Please try again.');
  }
  final mime = (response.headers['content-type'] ?? '')
      .split(';')
      .first
      .trim()
      .toLowerCase();
  const extensions = {
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/webp': 'webp',
    'image/gif': 'gif'
  };
  final extension = extensions[mime];
  if (extension == null || response.bodyBytes.isEmpty) {
    throw StateError('The server did not return a supported photo.');
  }
  final name = (pet.name ?? 'pet')
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  final id = (pet.petId ?? 'photo').replaceAll(RegExp(r'[^a-zA-Z0-9-]'), '');
  final filename = '${name.isEmpty ? "pet" : name}-$id.$extension';
  return platform.savePhoto(response.bodyBytes, filename, mime);
}
