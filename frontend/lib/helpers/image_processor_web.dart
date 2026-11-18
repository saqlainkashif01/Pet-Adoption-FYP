import 'package:flutter/foundation.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/pet_discovery_service.dart';

class ImageProcessor {
  Future<void> init() async {}

  Future<void> loadModel() async {
    debugPrint(
        'Web ImageProcessor: using backend breed recognition at http://localhost:3000/api/recognition');
  }

  Future<List<Map<String, String>>> runModel(Object imageFile) async {
    try {
      debugPrint('🌐 Web ImageProcessor: sending image to backend breed recognition...');
      final result = await PetDiscoveryService.recognize(imageFile);
      final candidates =
          (result['candidates'] as List? ?? []).cast<Map<String, dynamic>>();

      if (candidates.isNotEmpty) {
        return candidates.map((candidate) {
          final label = candidate['label'] as String? ?? '';
          final score = (candidate['score'] as num?)?.toDouble() ?? 0.0;
          return {
            "Animal": label,
            "Species": candidate['species'] as String? ?? '',
            "Confidence": score.toStringAsFixed(2),
          };
        }).toList();
      }

      final species = result['species'] as String?;
      if (species != null && species.isNotEmpty) {
        return [
          {
            "Animal": species,
            "Species": species,
            "Confidence": "1.00",
          }
        ];
      }
    } catch (e, stack) {
      debugPrint("❌ Web ImageProcessor.runModel error: $e");
      debugPrint("Stack trace: $stack");
      locator<IDialogService>().showBeautifulToast(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
    return [];
  }
}
