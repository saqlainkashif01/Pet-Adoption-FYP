import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import '../helpers/constants.dart';
import '../helpers/locator.dart';
import 'http_service.dart';
import 'pref_service.dart';

class CnnClassLabel {
  final String label;
  final String species;

  const CnnClassLabel(this.label, this.species);
}

class SpeciesAggregationResult {
  final double dogConfidence;
  final double catConfidence;
  final double birdConfidence;
  final String? detectedSpecies; // 'Dog', 'Cat', 'Bird', or null
  final String? topBreedLabel;
  final double? topBreedScore;
  final List<Map<String, dynamic>> topMatches;
  final bool isConfident;
  final bool isMixedOrUnlisted;

  bool get isBird => detectedSpecies?.toLowerCase() == 'bird';

  const SpeciesAggregationResult({
    required this.dogConfidence,
    required this.catConfidence,
    this.birdConfidence = 0.0,
    required this.detectedSpecies,
    required this.topBreedLabel,
    required this.topBreedScore,
    required this.topMatches,
    required this.isConfident,
    required this.isMixedOrUnlisted,
  });
}

class PetDiscoveryService {
  static const double speciesConfidenceThreshold = 0.50;
  static const double birdConfidenceThreshold = 0.50;
  static const double birdAutoFillConfidenceThreshold = 0.70;
  static const double specificBreedConfidenceThreshold = 0.50;
  static const double lowBreedConfidenceThreshold = 0.40;
  static const double highBreedConfidenceThreshold = 0.70;
  static const double splitBreedMarginThreshold = 0.15;

  /// Full 37-class CNN vocabulary in model output order (25 dog + 12 cat).
  static const List<CnnClassLabel> cnnClasses = [
    CnnClassLabel('Abyssinian', 'cat'),
    CnnClassLabel('American Bulldog', 'dog'),
    CnnClassLabel('American Pit Bull Terrier', 'dog'),
    CnnClassLabel('Basset Hound', 'dog'),
    CnnClassLabel('Beagle', 'dog'),
    CnnClassLabel('Bengal', 'cat'),
    CnnClassLabel('Birman', 'cat'),
    CnnClassLabel('Bombay', 'cat'),
    CnnClassLabel('Boxer', 'dog'),
    CnnClassLabel('British Shorthair', 'cat'),
    CnnClassLabel('Chihuahua', 'dog'),
    CnnClassLabel('Egyptian Mau', 'cat'),
    CnnClassLabel('English Cocker Spaniel', 'dog'),
    CnnClassLabel('English Setter', 'dog'),
    CnnClassLabel('German Shorthaired', 'dog'),
    CnnClassLabel('Great Pyrenees', 'dog'),
    CnnClassLabel('Havanese', 'dog'),
    CnnClassLabel('Japanese Chin', 'dog'),
    CnnClassLabel('Keeshond', 'dog'),
    CnnClassLabel('Leonberger', 'dog'),
    CnnClassLabel('Maine Coon', 'cat'),
    CnnClassLabel('Miniature Pinscher', 'dog'),
    CnnClassLabel('Newfoundland', 'dog'),
    CnnClassLabel('Persian', 'cat'),
    CnnClassLabel('Pomeranian', 'dog'),
    CnnClassLabel('Pug', 'dog'),
    CnnClassLabel('Ragdoll', 'cat'),
    CnnClassLabel('Russian Blue', 'cat'),
    CnnClassLabel('Saint Bernard', 'dog'),
    CnnClassLabel('Samoyed', 'dog'),
    CnnClassLabel('Scottish Terrier', 'dog'),
    CnnClassLabel('Shiba Inu', 'dog'),
    CnnClassLabel('Siamese', 'cat'),
    CnnClassLabel('Sphynx', 'cat'),
    CnnClassLabel('Staffordshire Bull Terrier', 'dog'),
    CnnClassLabel('Wheaten Terrier', 'dog'),
    CnnClassLabel('Yorkshire Terrier', 'dog'),
  ];

  /// Aggregates top-3 visual match probabilities per species (Dog, Cat, Bird)
  /// from the 37-class softmax output vector when available, or from labeled
  /// class probability entries / top candidates.
  static SpeciesAggregationResult aggregateSpeciesProbabilities(
      Map<String, dynamic> result) {
    List<Map<String, dynamic>> rankedEntries = [];

    final rawSoftmax =
        result['probabilities'] ?? result['scores'] ?? result['softmax'];
    final rawClassProbs = result['class_probabilities'];

    if (rawSoftmax is List &&
        rawSoftmax.length == cnnClasses.length &&
        rawSoftmax.every((e) => e is num)) {
      for (int i = 0; i < cnnClasses.length; i++) {
        final score = (rawSoftmax[i] as num).toDouble();
        final cls = cnnClasses[i];
        rankedEntries.add({
          'label': cls.label,
          'species': cls.species,
          'score': score,
        });
      }
      rankedEntries.sort(
        (a, b) => (b['score'] as num).compareTo(a['score'] as num),
      );
    } else if (rawClassProbs is List && rawClassProbs.isNotEmpty) {
      for (final item in rawClassProbs.whereType<Map>()) {
        final species = (item['species'] ?? '').toString().trim().toLowerCase();
        final rawScore = item['score'] ?? item['probability'];
        final score = rawScore is num ? rawScore.toDouble() : 0.0;
        rankedEntries.add({
          'label': (item['label'] ?? '').toString().trim(),
          'species': species,
          'score': score,
        });
      }
      rankedEntries.sort(
        (a, b) => (b['score'] as num).compareTo(a['score'] as num),
      );
    } else {
      final candidates = (result['candidates'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      for (final candidate in candidates) {
        rankedEntries.add(candidate);
      }
      rankedEntries.sort(
        (a, b) => ((b['score'] as num?) ?? 0).compareTo((a['score'] as num?) ?? 0),
      );
    }

    double top3SumFor(String species) {
      return rankedEntries
          .where(
            (e) =>
                (e['species'] ?? '').toString().trim().toLowerCase() == species,
          )
          .take(3)
          .fold<double>(
            0.0,
            (sum, e) => sum + (((e['score'] as num?) ?? 0).toDouble()),
          );
    }

    double dogConfidence = top3SumFor('dog');
    double catConfidence = top3SumFor('cat');
    double birdConfidence = top3SumFor('bird');

    if (rankedEntries.isEmpty) {
      final explicitDog = result['dog_confidence'];
      final explicitCat = result['cat_confidence'];
      final explicitBird = result['bird_confidence'];
      if (explicitDog is num) dogConfidence = explicitDog.toDouble();
      if (explicitCat is num) catConfidence = explicitCat.toDouble();
      if (explicitBird is num) birdConfidence = explicitBird.toDouble();
    }

    final speciesConfidences = <String, double>{
      'Dog': dogConfidence,
      'Cat': catConfidence,
      'Bird': birdConfidence,
    };

    String? detectedSpecies;
    double bestConfidence = 0.0;
    for (final entry in speciesConfidences.entries) {
      if (entry.value >= speciesConfidenceThreshold &&
          entry.value > bestConfidence) {
        bestConfidence = entry.value;
        detectedSpecies = entry.key;
      }
    }

    final targetLower = detectedSpecies?.toLowerCase();
    final speciesEntries = targetLower == null
        ? rankedEntries
        : rankedEntries
            .where(
              (e) =>
                  (e['species'] ?? '').toString().trim().toLowerCase() ==
                  targetLower,
            )
            .toList();

    final topMatches = speciesEntries.take(3).toList();
    final topEntry = topMatches.isNotEmpty ? topMatches.first : null;
    final topBreedLabel = topEntry?['label']?.toString().trim();
    final rawTopScore = topEntry?['score'];
    final double? topBreedScore =
        rawTopScore is num ? rawTopScore.toDouble() : null;

    final bool isConfident = detectedSpecies != null;
    final bool isMixedOrUnlisted = isConfident &&
        (topBreedScore == null ||
            topBreedScore < specificBreedConfidenceThreshold);

    return SpeciesAggregationResult(
      dogConfidence: dogConfidence,
      catConfidence: catConfidence,
      birdConfidence: birdConfidence,
      detectedSpecies: detectedSpecies,
      topBreedLabel: topBreedLabel,
      topBreedScore: topBreedScore,
      topMatches: topMatches,
      isConfident: isConfident,
      isMixedOrUnlisted: isMixedOrUnlisted,
    );
  }

  static HttpService get _http => locator<HttpService>();

  static Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic>? body;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        body = decoded;
      }
    } catch (_) {
      if (response.statusCode >= 400) {
        throw Exception(
            'Server error (${response.statusCode}): ${response.reasonPhrase ?? response.body}');
      }
    }

    if (body != null) {
      if (body['success'] != true) {
        final message = body['message'] ??
            body['error'] ??
            body['details'] ??
            'Could not complete this request (status: ${response.statusCode})';
        if (body['details'] != null && body['details'] != message) {
          debugPrint('❌ Underlying backend model error: ${body['details']}');
        }
        throw Exception(message);
      }
      return (body['data'] as Map<String, dynamic>?) ?? body;
    }

    if (response.statusCode >= 400) {
      throw Exception(
          'Request failed with status ${response.statusCode}: ${response.body}');
    }
    throw Exception('Unexpected response from server');
  }

  static Future<Map<String, dynamic>> recommendations() async =>
      _decode(await _http.getData('api/recommendations'));

  static Future<Map<String, dynamic>> petMatch(String petId) async =>
      _decode(await _http.getData('api/recommendations/$petId'));

  static Future<Map<String, dynamic>> petMatchForAdopter(
    String petId, {
    String? adopterId,
  }) async {
    final trimmed = adopterId?.trim() ?? '';
    final query = trimmed.isNotEmpty
        ? '?adopterId=${Uri.encodeQueryComponent(trimmed)}'
        : '';
    return _decode(await _http.getData('api/compatibility/$petId$query'));
  }

  static Future<Map<String, dynamic>> recognize(dynamic fileOrPath) async {
    final XFile pickedFile = fileOrPath is XFile
        ? fileOrPath
        : XFile(fileOrPath.toString());
    final bytes = await pickedFile.readAsBytes();

    final baseUrl = server_url.replaceAll(RegExp(r'/+$'), '');
    final token = await locator<PrefService>().getString(PrefKey.token);

    Future<http.Response> sendTo(String endpoint) async {
      final cleanEndpoint = endpoint.replaceFirst(RegExp(r'^/+'), '');
      final uri = Uri.parse('$baseUrl/$cleanEndpoint');
      final request = http.MultipartRequest('POST', uri);

      if (token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      request.headers['WLID'] = '94DE1528-DE42-498A-A07E-4A458E97240E';
      if (!kIsWeb) {
        request.headers['User-Agent'] = 'PetAdoptionFYP/1.0';
      }

      final multipartFile = http.MultipartFile.fromBytes(
        'image',
        bytes,
        filename: 'pet.jpg',
        contentType: MediaType('image', 'jpeg'),
      );
      request.files.add(multipartFile);

      final streamedResponse =
          await request.send().timeout(const Duration(seconds: 90));
      return await http.Response.fromStream(streamedResponse);
    }

    try {
      debugPrint('🌐 Sending image to breed recognition endpoint at $baseUrl/api/recognition');
      var response = await sendTo('api/recognition');
      if (response.statusCode == 404) {
        debugPrint(
            'ℹ️ /api/recognition returned 404, attempting fallback to /api/pets/recognize-breed');
        response = await sendTo('api/pets/recognize-breed');
      }
      if (response.statusCode >= 400) {
        debugPrint(
            '❌ Breed recognition API error HTTP ${response.statusCode}: ${response.body}');
      }
      final decoded = _decode(response);
      debugPrint('✅ Breed recognition result received successfully: ${decoded['candidates']}');
      return decoded;
    } catch (e, stack) {
      debugPrint('❌ PetDiscoveryService.recognize failed: $e');
      debugPrint('Stack trace: $stack');
      rethrow;
    }
  }

  static Future<void> saveCare(
      String petId, Map<String, dynamic> profile) async {
    _decode(await _http.putData('api/pet/$petId', {'care_profile': profile}));
  }
}
