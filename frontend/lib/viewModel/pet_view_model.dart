import 'dart:convert';
import 'package:http/http.dart' as http;
import '../helpers/constants.dart';
import '../models/response_models/stray_report.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:petadoption/helpers/api_error_helper.dart';
import 'package:petadoption/helpers/error_handler.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/helpers/breeds.dart';
import 'package:petadoption/models/health_info.dart';
import 'package:petadoption/models/message.dart';
import 'package:petadoption/models/pet_prediction_model.dart';
import 'package:petadoption/models/request_models/animal_breed_request.dart';
import 'package:petadoption/models/request_models/pet_request.dart';
import 'package:petadoption/models/request_models/single_pet.dart';
import 'package:petadoption/models/response_models/animal_Type.dart';
import 'package:petadoption/models/response_models/get_disability.dart';
import 'package:petadoption/models/response_models/health_info.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/services/pref_service.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import 'package:petadoption/viewModel/home_view_model.dart';
import 'package:petadoption/viewModel/my_pets_view_model.dart';
import 'package:petadoption/viewModel/startup_viewmodel.dart';
import 'package:petadoption/views/modals/animalBreed_modal.dart';

import '../models/response_models/breed_type.dart';
import '../models/response_models/get_disease.dart';
import '../models/response_models/get_vaccines.dart';
import '../services/pet_discovery_service.dart';
import '../helpers/identity_verification_helper.dart';
import '../views/modals/animalDisability_modal.dart';
import '../views/modals/animalDisease_modal.dart';
import '../views/modals/animal_Vaccination_modal.dart';

String tag = "petviewModel";

class PetViewModel extends BaseViewModel {
  NavigationService get _navigationService => locator<NavigationService>();

  IDialogService get _dialogService => locator<IDialogService>();
  IAPIService get _apiService => locator<IAPIService>();
  StartupViewModel get _startModel => locator<StartupViewModel>();
  GlobalService get _globalService => locator<GlobalService>();
  PrefService get _prefService => locator<PrefService>();
  bool get canManageHealthCatalog =>
      _globalService.getuser()?.role?.toLowerCase() == 'admin';

  bool checkVersion = true;
  String? path;
  XFile? selectedPhoto;
  Uint8List? selectedPhotoBytes;
  String? _draftOwnerUserId;
  String draftName = '';
  String draftAge = '';
  String draftDescription = '';
  Map<String, dynamic> careProfile = {};
  String? recognitionToken;
  List<Map<String, dynamic>> topVisualMatches = [];
  bool isAnalyzingBreed = false;
  bool isAnimalTypeLockedByAi = false;
  bool _isSubmitting = false;
  int draftRevision = 0;

  String unifiedVerificationStatus = IdentityVerificationHelper.statusVerified;

  bool get isVerificationVerified =>
      IdentityVerificationHelper.isVerified(unifiedVerificationStatus);

  bool get isVerificationPending =>
      IdentityVerificationHelper.normalizeStatus(unifiedVerificationStatus) ==
      IdentityVerificationHelper.statusPending;

  void setUnifiedVerificationStatus(String status) {
    unifiedVerificationStatus = IdentityVerificationHelper.normalizeStatus(status);
    notifyListeners();
  }

  Future<String> checkUnifiedVerificationStatus() async {
    final user = _globalService.getuser();
    final userId = user?.userId;
    if (userId == null || userId.isEmpty) {
      unifiedVerificationStatus = IdentityVerificationHelper.statusUnverified;
      notifyListeners();
      return unifiedVerificationStatus;
    }
    if (user?.role?.toLowerCase() == 'admin') {
      unifiedVerificationStatus = IdentityVerificationHelper.statusVerified;
      notifyListeners();
      return unifiedVerificationStatus;
    }
    final status = await IdentityVerificationHelper.fetchUnifiedStatus(
      userId,
      _apiService,
    );
    unifiedVerificationStatus = status;
    notifyListeners();
    return unifiedVerificationStatus;
  }

  /// Optional test hook overriding [PetDiscoveryService.recognize].
  Future<Map<String, dynamic>> Function(XFile photo)? recognizePhotoOverride;

  /// Optional test hook overriding photo picking.
  Future<XFile?> Function(ImageSource source)? pickImageOverride;

  static const String uploadPhotoHelperText =
      'Upload a clear pet photo first to detect animal type';
  static const String aiHighConfidenceCaption =
      'AI Visual Match • Tap a chip above to adjust';
  static const String aiModerateConfidenceCaption =
      'AI Visual Suggestion (Close match) • Confirm or tap a chip above';
  static const String aiLowConfidenceCaption =
      'Low visual certainty • Defaulted to Mixed / Local (tap a chip to override)';
  static const String aiVerifiedCaption = aiHighConfidenceCaption;
  static const String birdLimitedCoverageMessage =
      'Limited bird species coverage from ImageNet; please select the bird variety manually below.';
  static const String unclearPhotoDialogMessage =
      'Unable to identify the pet clearly. Please upload a clear, well-lit photo of your cat, dog, or bird.';

  bool get hasPhoto =>
      (path != null && path!.trim().isNotEmpty) || selectedPhotoBytes != null;

  bool get isBirdDetected =>
      hasPhoto && selectedAnimalTypeName?.trim().toLowerCase() == 'bird';

  bool get shouldShowBirdCoverageNote {
    if (!isBirdDetected) return false;
    if (topVisualMatches.isEmpty) {
      return selectedBreedName == null || selectedBreedName!.trim().isEmpty;
    }
    final topScore =
        (topVisualMatches.first['score'] as num?)?.toDouble() ?? 0.0;
    return topScore < PetDiscoveryService.birdAutoFillConfidenceThreshold;
  }

  bool get isAnimalTypeLocked => true;

  bool get isBreedLocked =>
      !hasPhoto ||
      selectedAnimalTypeId == null ||
      selectedAnimalTypeId!.trim().isEmpty;

  /// Normalizes a raw confidence score (`0.0–1.0` or `0–100`) to `0.0–1.0`.
  static double normalizeConfidenceScore(double? raw) {
    if (raw == null || raw.isNaN) return 0.0;
    if (raw > 1.0) return (raw / 100.0).clamp(0.0, 1.0);
    return raw.clamp(0.0, 1.0);
  }

  /// Classifies sorted breed predictions into High, Moderate (split), or Low
  /// confidence tiers based on `top1` score and `top1 - top2` margin.
  static BreedConfidenceTier classifyConfidenceTier(
    List<Map<String, dynamic>> matches, {
    double? fallbackTopScore,
  }) {
    final top1 = matches.isNotEmpty
        ? normalizeConfidenceScore((matches[0]['score'] as num?)?.toDouble())
        : normalizeConfidenceScore(fallbackTopScore);
    final top2 = matches.length > 1
        ? normalizeConfidenceScore((matches[1]['score'] as num?)?.toDouble())
        : 0.0;

    if (top1 < PetDiscoveryService.lowBreedConfidenceThreshold) {
      return BreedConfidenceTier.low;
    }
    if (top1 >= PetDiscoveryService.highBreedConfidenceThreshold &&
        (top1 - top2) > PetDiscoveryService.splitBreedMarginThreshold) {
      return BreedConfidenceTier.high;
    }
    return BreedConfidenceTier.moderate;
  }

  BreedConfidenceTier get breedConfidenceTier =>
      classifyConfidenceTier(topVisualMatches);

  String? get fallbackBreedChipLabel {
    if (!hasPhoto || isBirdDetected || topVisualMatches.isEmpty) return null;
    if (breedConfidenceTier == BreedConfidenceTier.high) return null;
    final species = selectedAnimalTypeName?.trim().toLowerCase();
    return species == 'cat' ? 'Domestic Shorthair' : 'Mixed Breed';
  }

  String? get visualMatchesSubtitle {
    if (!hasPhoto || isBirdDetected || topVisualMatches.isEmpty) return null;
    if (breedConfidenceTier == BreedConfidenceTier.moderate) {
      return 'Visual traits shared across close matches — tap to confirm';
    }
    return null;
  }

  String? get animalTypeHelperText {
    if (!hasPhoto) return uploadPhotoHelperText;
    if (isAnimalTypeLockedByAi ||
        (selectedAnimalTypeId != null &&
            selectedAnimalTypeId!.trim().isNotEmpty)) {
      if (topVisualMatches.isEmpty) {
        return aiHighConfidenceCaption;
      }
      return switch (breedConfidenceTier) {
        BreedConfidenceTier.high => aiHighConfidenceCaption,
        BreedConfidenceTier.moderate => aiModerateConfidenceCaption,
        BreedConfidenceTier.low => aiLowConfidenceCaption,
      };
    }
    return uploadPhotoHelperText;
  }

  bool get isSubmitting => _isSubmitting;

  String? get _currentUserId => _globalService.getuser()?.userId;
  String? _draftKeyForUser(String? userId) =>
      (userId == null || userId.isEmpty) ? null : 'add_pet_draft_$userId';

  bool get hasDraftContent =>
      draftName.trim().isNotEmpty ||
      draftAge.trim().isNotEmpty ||
      draftDescription.trim().isNotEmpty ||
      (selectedAnimalTypeId != null && selectedAnimalTypeId!.isNotEmpty) ||
      (selectedBreedName != null && selectedBreedName!.trim().isNotEmpty) ||
      gender != 'Male' ||
      careProfile.values.any((v) => v != null && v != 'unknown') ||
      path != null ||
      selectedPhotoBytes != null;

  void _clearInMemoryDraft() {
    draftName = '';
    draftAge = '';
    draftDescription = '';
    path = null;
    selectedPhoto = null;
    selectedPhotoBytes = null;
    recognitionToken = null;
    topVisualMatches = [];
    careProfile = {};
    selectedAnimalTypeId = null;
    selectedAnimalTypeName = null;
    selectedBreedId = null;
    selectedBreedName = null;
    animaltypeController.clear();
    gender = 'Male';
    isAnalyzingBreed = false;
    isAnimalTypeLockedByAi = false;
    _isSubmitting = false;
    _draftOwnerUserId = null;
    draftRevision++;
  }

  Future<void> clearDraft() async {
    final key = _draftKeyForUser(_currentUserId);
    _clearInMemoryDraft();
    if (key != null) {
      await _prefService.prefs.remove(key);
    }
    notifyListeners();
  }

  Future<void> _saveDraftToPrefs() async {
    final userId = _currentUserId;
    final key = _draftKeyForUser(userId);
    if (key == null) return;
    _draftOwnerUserId = userId;

    if (!hasDraftContent) {
      await _prefService.prefs.remove(key);
      return;
    }

    final payload = <String, dynamic>{
      'name': draftName,
      'age': draftAge,
      'description': draftDescription,
      'animal_id': selectedAnimalTypeId,
      'animal_name': selectedAnimalTypeName,
      'breed_id': selectedBreedId,
      'breed_name': selectedBreedName,
      'gender': gender,
      'care_profile': careProfile,
      'recognition_token': recognitionToken,
      'top_visual_matches': topVisualMatches,
      'animal_type_locked_by_ai': isAnimalTypeLockedByAi,
      if (!kIsWeb && path != null && path!.isNotEmpty) 'image_path': path,
    };
    await _prefService.prefs.setString(key, jsonEncode(payload));
  }

  Future<bool> restoreDraftForCurrentUser() async {
    final userId = _currentUserId;
    final key = _draftKeyForUser(userId);

    if (_draftOwnerUserId != null && _draftOwnerUserId != userId) {
      _clearInMemoryDraft();
    }

    bool restored = false;
    if (key != null) {
      final raw = _prefService.prefs.getString(key);
      if (raw != null && raw.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            draftName = (decoded['name'] ?? '').toString();
            draftAge = (decoded['age'] ?? '').toString();
            draftDescription = (decoded['description'] ?? '').toString();
            selectedAnimalTypeId = decoded['animal_id']?.toString();
            selectedAnimalTypeName = decoded['animal_name']?.toString();
            animaltypeController.text = selectedAnimalTypeName ?? '';
            selectedBreedId = decoded['breed_id']?.toString();
            selectedBreedName = decoded['breed_name']?.toString();
            final savedGender = decoded['gender']?.toString();
            gender = (savedGender == 'Male' || savedGender == 'Female')
                ? savedGender!
                : 'Male';
            final rawCare = decoded['care_profile'];
            if (rawCare is Map) {
              careProfile = rawCare.map((k, v) => MapEntry(
                    k.toString(),
                    (k == 'exercise_minutes' || k == 'max_hours_alone') &&
                            v is num
                        ? v.toInt()
                        : v,
                  ));
            }
            recognitionToken = decoded['recognition_token']?.toString();
            final rawMatches = decoded['top_visual_matches'];
            if (rawMatches is List) {
              topVisualMatches = rawMatches
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .take(3)
                  .toList();
            } else {
              topVisualMatches = [];
            }
            final restoredAiLock = decoded['animal_type_locked_by_ai'] == true;
            _draftOwnerUserId = userId;

            if (!kIsWeb &&
                selectedPhotoBytes == null &&
                decoded['image_path'] is String &&
                (decoded['image_path'] as String).isNotEmpty) {
              final savedPath = decoded['image_path'] as String;
              try {
                final file = XFile(savedPath);
                final bytes = await file.readAsBytes();
                selectedPhoto = file;
                selectedPhotoBytes = bytes;
                path = savedPath;
              } catch (_) {
                // Saved local path no longer accessible; keep other draft fields intact
              }
            }
            if (!hasPhoto) {
              selectedAnimalTypeId = null;
              selectedAnimalTypeName = null;
              animaltypeController.clear();
              selectedBreedId = null;
              selectedBreedName = null;
              recognitionToken = null;
              topVisualMatches = [];
              isAnimalTypeLockedByAi = false;
            } else {
              isAnimalTypeLockedByAi = restoredAiLock ||
                  (selectedAnimalTypeId != null &&
                      selectedAnimalTypeId!.trim().isNotEmpty);
            }
            restored = hasDraftContent;
          }
        } catch (e) {
          debugPrint('Failed to restore add pet draft: $e');
        }
      }
    }

    if (!restored && _draftOwnerUserId == userId && hasDraftContent) {
      restored = true;
    }

    draftRevision++;
    notifyListeners();
    return restored;
  }

  void updateDraftTextFields({
    String? name,
    String? age,
    String? description,
  }) {
    final hadDraft = hasDraftContent;
    if (name != null) draftName = name;
    if (age != null) draftAge = age;
    if (description != null) draftDescription = description;
    _saveDraftToPrefs();
    if (hadDraft != hasDraftContent) {
      notifyListeners();
    }
  }

  void resetDraft() {
    clearDraft();
  }

  Future<void> prefillFromRescuedStray(StrayReport report) async {
    await clearDraft();
    draftName = 'Rescued ${report.detectedBreed ?? report.species}';
    draftAge = '1';
    final notes = (report.description != null && report.description!.trim().isNotEmpty)
        ? report.description!.trim()
        : (report.locationLabel != null ? 'Rescued near ${report.locationLabel}.' : 'Rescued stray saved by shelter.');
    draftDescription = 'Rescued stray. Backstory: $notes';
    selectedAnimalTypeName = report.species;
    animaltypeController.text = report.species;
    if (report.detectedBreed != null && report.detectedBreed!.trim().isNotEmpty) {
      selectedBreedName = report.detectedBreed!.trim();
    }
    final photo = report.rescueProofUrl ?? report.photoUrl;
    if (photo != null && photo.trim().isNotEmpty) {
      path = photo.trim();
      _downloadPhotoBytesForPrefill(photo.trim());
    }
    _draftOwnerUserId = _currentUserId;
    await _saveDraftToPrefs();
    draftRevision++;
    notifyListeners();
  }

  Future<void> _downloadPhotoBytesForPrefill(String photoUrl) async {
    try {
      String resolvedUrl = photoUrl.trim();
      if (!resolvedUrl.startsWith('http://') && !resolvedUrl.startsWith('https://')) {
        final base = ApiConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
        final cleanPath = resolvedUrl.replaceFirst(RegExp(r'^/+'), '');
        resolvedUrl = '$base/$cleanPath';
      }
      final uri = Uri.tryParse(resolvedUrl);
      if (uri != null) {
        final res = await http.get(uri);
        if (res.statusCode >= 200 && res.statusCode < 300) {
          selectedPhotoBytes = res.bodyBytes;
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  void setCareProfile(Map<String, dynamic> value) {
    careProfile = Map<String, dynamic>.from(value);
    _saveDraftToPrefs();
    notifyListeners();
  }

  void selectRecognitionPhoto(
    String value, {
    XFile? photoFile,
    Uint8List? bytes,
  }) {
    path = value;
    if (photoFile != null) selectedPhoto = photoFile;
    if (bytes != null) selectedPhotoBytes = bytes;
    _draftOwnerUserId = _currentUserId;
    recognitionToken = null;
    _saveDraftToPrefs();
    notifyListeners();
  }

  static String normalizeBreedName(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  static BreedSelection findMatchingBreed(
    List<BreedType> available,
    String label,
  ) {
    final target = normalizeBreedName(label);
    final exactMatches = available.where(
      (b) => normalizeBreedName(b.name) == target,
    );
    if (exactMatches.isNotEmpty) {
      final matched = exactMatches.first;
      return BreedSelection(
        selectedBreedId: matched.breedId,
        selectedBreedName: matched.name,
      );
    }
    return BreedSelection(
      selectedBreedId: '0',
      selectedBreedName: label.trim(),
    );
  }

  static AiDetectionSummary parseAiDetection(Map<String, dynamic> result) {
    final aggregated =
        PetDiscoveryService.aggregateSpeciesProbabilities(result);
    final rawSpecies = aggregated.detectedSpecies ??
        ((aggregated.topMatches.isNotEmpty
                    ? aggregated.topMatches.first['species']
                    : null) ??
                result['species'])
            ?.toString()
            .trim();
    final normalizedSpecies = (rawSpecies ?? '').toLowerCase();
    return AiDetectionSummary(
      species: rawSpecies,
      normalizedSpecies: normalizedSpecies,
      topBreedLabel: aggregated.topBreedLabel,
      topScore: aggregated.topBreedScore,
      dogConfidence: aggregated.dogConfidence,
      catConfidence: aggregated.catConfidence,
      birdConfidence: aggregated.birdConfidence,
      topMatches: aggregated.topMatches,
      isMixedOrUnlisted: aggregated.isMixedOrUnlisted,
      isConfident: aggregated.isConfident,
      recognitionToken: result['recognition_token'] as String?,
      note: result['note'] as String?,
    );
  }

  static BreedSelection _findPreferredMixedBreed(
    List<BreedType> available,
    List<String> preferredLabels,
  ) {
    for (final label in preferredLabels) {
      final target = normalizeBreedName(label);
      final exact = available.where((b) => normalizeBreedName(b.name) == target);
      if (exact.isNotEmpty) {
        final matched = exact.first;
        return BreedSelection(
          selectedBreedId: matched.breedId,
          selectedBreedName: matched.name,
        );
      }
    }
    return findMatchingBreed(available, preferredLabels.first);
  }

  /// Selects the initial breed for a verified pet photo using confidence-tiered
  /// rules:
  /// - Birds: pre-fills detected variety only when #1 confidence >= 70%.
  /// - Low confidence (`top1 < 40%`): pre-fills `'Domestic Shorthair'` (Cat)
  ///   or `'Mixed Breed'` / `'Indie / Local Rescue'` (Dog).
  /// - Moderate / split (`40% <= top1 < 70%` or `top1 - top2 <= 15%`):
  ///   pre-fills `top1` (falling back to Domestic Shorthair / Mixed Breed).
  /// - High confidence (`top1 >= 70%` and `top1 - top2 > 15%`): auto-fills `top1`.
  static BreedSelection selectInitialBreed(
    List<BreedType> availableBreeds,
    AiDetectionSummary detection,
  ) {
    if (detection.normalizedSpecies == 'bird') {
      final score = normalizeConfidenceScore(detection.topScore);
      if (score >= PetDiscoveryService.birdAutoFillConfidenceThreshold &&
          detection.topBreedLabel != null &&
          detection.topBreedLabel!.isNotEmpty) {
        return findMatchingBreed(availableBreeds, detection.topBreedLabel!);
      }
      return BreedSelection();
    }

    final tier = classifyConfidenceTier(
      detection.topMatches,
      fallbackTopScore: detection.topScore,
    );
    final mixedCandidates = detection.normalizedSpecies == 'cat'
        ? const ['Domestic Shorthair', 'Mixed Breed']
        : const ['Mixed Breed', 'Indie / Local Rescue', 'Local / Indie'];

    if (tier == BreedConfidenceTier.low) {
      return _findPreferredMixedBreed(availableBreeds, mixedCandidates);
    }

    if (detection.topBreedLabel != null &&
        detection.topBreedLabel!.isNotEmpty) {
      return findMatchingBreed(availableBreeds, detection.topBreedLabel!);
    }

    if (tier == BreedConfidenceTier.moderate) {
      return _findPreferredMixedBreed(availableBreeds, mixedCandidates);
    }

    return BreedSelection();
  }

  Future<void> confirmBreed(
      Map<String, dynamic> candidate, Map<String, dynamic> result) async {
    if (!await setAnimaltype(candidate['species'] as String)) {
      throw Exception('Choose an animal type manually.');
    }
    final available = await loadBreedsForAnimalType(
      selectedAnimalTypeId!,
      animalTypeName: selectedAnimalTypeName,
    );
    final matches = available.where((b) =>
        normalizeBreedName(b.name) ==
        normalizeBreedName(candidate['label'] as String));
    if (matches.isEmpty) {
      throw Exception(
          'This breed is not in the catalogue yet. Choose or add the breed manually.');
    }
    selectedBreedId = matches.first.breedId;
    selectedBreedName = matches.first.name;
    recognitionToken = result['recognition_token'] as String?;
    _saveDraftToPrefs();
    notifyListeners();
  }

  TextEditingController vaccinationController = TextEditingController();
  TextEditingController diseaseController = TextEditingController();
  TextEditingController disabilityController = TextEditingController();

  TextEditingController petNameController = TextEditingController();
  TextEditingController animaltypeController = TextEditingController();
  List<AnimalType>? animals;
  List<Map<String, dynamic>>? predictions;

  PetPrediction? predictionsModel;

  void loadModel() {
    _dialogService.showBeautifulToast(
        'Use Choose photo & check breed to analyse a photo.');
  }

  Future<String?> savePetImagePath({ImageSource source = ImageSource.gallery}) async {
    if (!isVerificationVerified) {
      return IdentityVerificationHelper.petListingUnverifiedMessage;
    }
    try {
      final photo = pickImageOverride != null
          ? await pickImageOverride!(source)
          : await ImagePicker().pickImage(
              source: source,
              maxWidth: 1600,
              maxHeight: 1600,
              imageQuality: 90,
            );
      if (photo == null) return null;

      return await analyzePhotoAndApply(photo);
    } on PlatformException catch (e) {
      return 'Unable to access ${source == ImageSource.camera ? "camera" : "gallery"}: ${e.message ?? e.code}';
    }
  }

  Future<AnimalType?> _resolveAnimalTypeByName(String type) async {
    try {
      var animalRes = await _apiService
          .getAnimalType()
          .timeout(const Duration(seconds: 10));
      if (animalRes.errorCode == "PA0004" && animalRes.data is List) {
        animals = (animalRes.data as List)
            .map((json) => AnimalType.fromJson(json as Map<String, dynamic>))
            .toList();
        for (final animal in animals!) {
          if (animal.name.toLowerCase() == type.toLowerCase()) {
            return animal;
          }
        }
      }
    } catch (e, s) {
      debugPrint("ERROR in _resolveAnimalTypeByName(): $e");
      printError(error: e.toString(), stack: s.toString(), tag: tag);
    }
    return null;
  }

  Future<String?> analyzePhotoAndApply(
    XFile photo, {
    Uint8List? bytesOverride,
  }) async {
    if (isAnalyzingBreed) return null;
    final bytes = bytesOverride ?? await photo.readAsBytes();

    isAnalyzingBreed = true;
    notifyListeners();

    try {
      final recognizer =
          recognizePhotoOverride ?? PetDiscoveryService.recognize;
      final result = await recognizer(photo);
      final detection = parseAiDetection(result);
      final isSupportedSpecies = detection.normalizedSpecies == 'dog' ||
          detection.normalizedSpecies == 'cat' ||
          detection.normalizedSpecies == 'bird';

      if (!isSupportedSpecies || !detection.isConfident) {
        return unclearPhotoDialogMessage;
      }

      final canonicalSpecies = switch (detection.normalizedSpecies) {
        'dog' => 'Dog',
        'cat' => 'Cat',
        'bird' => 'Bird',
        _ => '',
      };
      final matchedAnimal = await _resolveAnimalTypeByName(canonicalSpecies);
      if (matchedAnimal == null) {
        return 'Could not match detected species ($canonicalSpecies) with animal catalogue. Please try again.';
      }

      path = photo.path;
      selectedPhoto = photo;
      selectedPhotoBytes = bytes;
      _draftOwnerUserId = _currentUserId;
      selectedAnimalTypeId = matchedAnimal.animalId;
      selectedAnimalTypeName = matchedAnimal.name;
      animaltypeController.text = matchedAnimal.name;
      isAnimalTypeLockedByAi = true;
      recognitionToken = detection.recognitionToken;
      topVisualMatches = detection.topMatches;

      final availableBreeds = await loadBreedsForAnimalType(
        selectedAnimalTypeId!,
        animalTypeName: selectedAnimalTypeName,
      );
      breeds = availableBreeds;
      final match = selectInitialBreed(availableBreeds, detection);
      selectedBreedId = match.selectedBreedId;
      selectedBreedName = match.selectedBreedName;

      await _saveDraftToPrefs();

      if (selectedBreedName != null && selectedAnimalTypeName != null) {
        _dialogService.showBeautifulToast(
          'Identified as $selectedBreedName ($selectedAnimalTypeName)',
        );
      } else if (selectedAnimalTypeName != null) {
        _dialogService.showBeautifulToast(
          'Identified as $selectedAnimalTypeName',
        );
      }
      return null;
    } catch (e, stack) {
      debugPrint('❌ Breed recognition error in PetViewModel: $e');
      debugPrint('Stack trace: $stack');
      final raw = e.toString().replaceFirst('Exception: ', '').trim();
      final lower = raw.toLowerCase();
      if (lower.contains('jpeg') ||
          lower.contains('smaller than') ||
          lower.contains('could not be read') ||
          lower.contains('choose a photo')) {
        return raw;
      }
      return unclearPhotoDialogMessage;
    } finally {
      isAnalyzingBreed = false;
      notifyListeners();
    }
  }

  Future<String?> pickPhotoAndRecognizeBreed() async => savePetImagePath();

  Future<bool> setAnimaltype(String type) async {
    debugPrint("🐾 setAnimaltype() started with type='$type'");
    final matched = await _resolveAnimalTypeByName(type);
    if (matched != null) {
      selectedAnimalTypeId = matched.animalId;
      selectedAnimalTypeName = matched.name;
      animaltypeController.text = matched.name;
      return true;
    }
    return false;
  }

  String? selectedAnimalTypeId;
  String? selectedAnimalTypeName;
  Future<AnimalSelection> getAnimalType({bool persistDraft = true}) async {
    if (isAnimalTypeLocked) {
      return AnimalSelection(
        selectedAnimalId: selectedAnimalTypeId,
        selectedAnimalName: selectedAnimalTypeName,
      );
    }
    try {
      loading(true);

      var animalRes = await _apiService.getAnimalType();

      if (animalRes.errorCode == "PA0004") {
        debugPrint(animalRes.data.toString());

        // Parse the response
        animals = (animalRes.data as List)
            .map((json) => AnimalType.fromJson(json as Map<String, dynamic>))
            .toList();

        // Get all names for the dialog
        if (animals != null && animals!.isNotEmpty) {
          List<String> animalNames = animals!.map((a) => a.name).toList();

          // Show select dialog and wait for user selection (assumed returns index)
          int? selectedIndex = await _dialogService.showSelect(
            Message(
                description: "Please Select Animal Type", items: animalNames),
          );

          if (selectedIndex >= 0 && selectedIndex < animals!.length) {
            // Assign selected animal_id
            if (selectedAnimalTypeId != animals![selectedIndex].animalId) {
              selectedBreedId = null;
              selectedBreedName = null;
            }
            selectedAnimalTypeId = animals![selectedIndex].animalId;
            selectedAnimalTypeName = animals![selectedIndex].name;
            if (persistDraft) await _saveDraftToPrefs();
            return AnimalSelection(
                selectedAnimalId: selectedAnimalTypeId,
                selectedAnimalName: selectedAnimalTypeName);
          } else {
            debugPrint("No animal selected or invalid selection.");
          }
        }
      } else {
        await _dialogService.showApiError(animalRes.data);
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occured When Renew User Token", e.toString(), s);
      debugPrint(e.toString());
      return AnimalSelection(
          selectedAnimalId: selectedAnimalTypeId,
          selectedAnimalName: selectedAnimalTypeName);
    } finally {
      notifyListeners();
      loading(false);
    }
    return AnimalSelection(
        selectedAnimalId: selectedAnimalTypeId,
        selectedAnimalName: selectedAnimalTypeName);
  }

  String? selectedBreedId;
  String? selectedBreedName;
  List<BreedType>? breeds;

  String? _resolveAnimalTypeName(
    String animalTypeId, {
    String? animalTypeName,
    List<BreedType> loadedBreeds = const [],
  }) {
    final explicit = animalTypeName?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;

    if (selectedAnimalTypeId == animalTypeId &&
        selectedAnimalTypeName != null &&
        selectedAnimalTypeName!.trim().isNotEmpty) {
      return selectedAnimalTypeName!.trim();
    }

    if (animals != null) {
      for (final a in animals!) {
        if (a.animalId.trim() == animalTypeId.trim() &&
            a.name.trim().isNotEmpty) {
          return a.name.trim();
        }
      }
    }

    for (final b in loadedBreeds) {
      final breedAnimal = b.animal?.trim();
      if (breedAnimal != null && breedAnimal.isNotEmpty) {
        return breedAnimal;
      }
    }
    return null;
  }

  Future<List<BreedType>> loadBreedsForAnimalType(
    String animalTypeId, {
    String? animalTypeName,
  }) async {
    var breedRes =
        await _apiService.getAnimalBreed(GetAnimal(id: animalTypeId));

    List<BreedType> loadedBreeds = [];
    if (breedRes.errorCode == "PA0004" && breedRes.data is List) {
      debugPrint(breedRes.data.toString());
      loadedBreeds = (breedRes.data as List)
          .map((json) => BreedType.fromJson(json as Map<String, dynamic>))
          .toList();
    }

    final resolvedAnimalName = _resolveAnimalTypeName(
      animalTypeId,
      animalTypeName: animalTypeName,
      loadedBreeds: loadedBreeds,
    );

    loadedBreeds = loadedBreeds.where((b) {
      final idMatches = b.animalId == null ||
          b.animalId!.trim().isEmpty ||
          b.animalId!.trim() == animalTypeId.trim();
      final nameMatches = resolvedAnimalName == null ||
          b.animal == null ||
          b.animal!.trim().isEmpty ||
          b.animal!.trim().toLowerCase() == resolvedAnimalName.toLowerCase();
      return idMatches && nameMatches;
    }).toList();

    // Merge loaded breeds with manual breed options strictly for this animal type
    final manualList = getManualBreeds(resolvedAnimalName ?? animalTypeId);
    final existingNamesLower = <String, BreedType>{};
    for (final b in loadedBreeds) {
      existingNamesLower[b.name.trim().toLowerCase()] = b;
    }

    final combined = <BreedType>[...loadedBreeds];
    for (final manualBreed in manualList) {
      final key = manualBreed.trim().toLowerCase();
      if (!existingNamesLower.containsKey(key)) {
        final newBreed = BreedType(
          breedId:
              'manual_${manualBreed.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}',
          name: manualBreed,
          animalId: animalTypeId,
          animal: resolvedAnimalName,
        );
        combined.add(newBreed);
        existingNamesLower[key] = newBreed;
      }
    }
    return combined;
  }

  Future<BreedSelection?> getAnimalBreed(
    String? selectedAnimalTypeId, {
    String? animalTypeName,
    bool persistDraft = true,
  }) async {
    if (persistDraft && !hasPhoto) {
      return null;
    }
    try {
      loading(true);
      if (selectedAnimalTypeId != null &&
          selectedAnimalTypeId.trim().isNotEmpty) {
        final combined = await loadBreedsForAnimalType(
          selectedAnimalTypeId,
          animalTypeName: animalTypeName,
        );
        if (persistDraft) {
          breeds = combined;
        }

        // Get all names for the dialog
        if (combined.isNotEmpty) {
          List<String> breedNames = combined.map((a) => a.name).toList();

          // Show select dialog and wait for user selection
          int? selectedIndex = await _dialogService.showSelect(
            Message(description: "Please Select Breed", items: breedNames),
          );

          if (selectedIndex >= 0 && selectedIndex < combined.length) {
            final chosen = combined[selectedIndex];
            if (persistDraft) {
              selectedBreedId = chosen.breedId;
              selectedBreedName = chosen.name;
              await _saveDraftToPrefs();
            }

            return BreedSelection(
                selectedBreedId: chosen.breedId,
                selectedBreedName: chosen.name);
          } else {
            debugPrint("No breed selected or invalid selection.");
          }
        } else {
          await _dialogService.showAlert(Message(
              description: "No supported breeds configured for this animal."));
        }
      } else {
        await _dialogService.showAlert(
            Message(description: "Please Select The Animal Type First"));
        loading(false);
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occurred When Getting Breeds", e.toString(), s);
      debugPrint(e.toString());
      if (persistDraft &&
          selectedBreedId != null &&
          selectedBreedName != null) {
        return BreedSelection(
            selectedBreedId: selectedBreedId!,
            selectedBreedName: selectedBreedName!);
      }
    } finally {
      notifyListeners();
      loading(false);
    }
    if (!persistDraft || selectedBreedId == null) return null;
    return BreedSelection(
        selectedBreedId: selectedBreedId, selectedBreedName: selectedBreedName);
  }

  String gender = "Male";

  Future<String> getGender({bool persistDraft = true}) async {
    List<String> genders = ["Male", "Female"];

    int? selectedIndex = await _dialogService.showSelect(
      Message(description: "Please Select Animal Type", items: genders),
    );

    if (selectedIndex >= 0 && selectedIndex < genders.length) {
      // Assign selected gender
      gender = genders[selectedIndex];
      if (persistDraft) await _saveDraftToPrefs();
    }

    notifyListeners();
    return gender;
  }

  void addanimalType() async {
    if (isAnimalTypeLocked) return;
    await _navigationService.pushModalBottom(Routes.animalType_modal,
        data: null);
  }

  Future<void> addanimalBreed() async {
    if (!hasPhoto) {
      await _dialogService
          .showAlert(Message(description: uploadPhotoHelperText));
      loading(false);
      return;
    }
    if (selectedAnimalTypeId != null) {
      final added =
          await _navigationService.pushModalBottom(Routes.animalBreed_modal,
              data: AnimalbreedModal(
                petId: selectedAnimalTypeId!,
                animalName: selectedAnimalTypeName,
              ));
      if (added != null && added is String && added.trim().isNotEmpty) {
        selectedBreedName = added.trim();
        if (breeds != null) {
          final match = breeds!.where((b) =>
              b.name.trim().toLowerCase() == selectedBreedName!.toLowerCase());
          if (match.isNotEmpty) {
            selectedBreedId = match.first.breedId;
          } else {
            selectedBreedId = '0';
          }
        } else {
          selectedBreedId = '0';
        }
        await _saveDraftToPrefs();
        notifyListeners();
      }
    } else {
      await _dialogService.showAlert(
          Message(description: "Please Select The Animal Type First"));
      loading(false);
    }
  }

  void removeImage() {
    path = null;
    selectedPhoto = null;
    selectedPhotoBytes = null;
    recognitionToken = null;
    topVisualMatches = [];
    isAnalyzingBreed = false;
    isAnimalTypeLockedByAi = false;
    selectedAnimalTypeId = null;
    selectedAnimalTypeName = null;
    animaltypeController.clear();
    selectedBreedId = null;
    selectedBreedName = null;
    breeds = null;
    _saveDraftToPrefs();
    notifyListeners();
  }

  /// Applies a visual match chip as the selected breed within the locked species.
  Future<void> selectBreedFromMatch(Map<String, dynamic> match) async {
    final label = match['label']?.toString().trim();
    if (label == null || label.isEmpty || selectedAnimalTypeId == null) return;
    final availableBreeds = breeds ??
        await loadBreedsForAnimalType(
          selectedAnimalTypeId!,
          animalTypeName: selectedAnimalTypeName,
        );
    breeds = availableBreeds;
    final selection = findMatchingBreed(availableBreeds, label);
    if (selection.selectedBreedId != null ||
        selection.selectedBreedName != null) {
      selectedBreedId = selection.selectedBreedId;
      selectedBreedName = selection.selectedBreedName;
      await _saveDraftToPrefs();
      notifyListeners();
    }
  }

  Future<void> savePetImage(String petId) async {
    if (path != null) {
      final status = await _apiService.uploadPetImage(path!, petId);
      if (status.data != null) {
        debugPrint("Upload success: ${status.data}");
      } else {
        debugPrint("Upload failed: ${status.errorCode}");
      }
    }
  }

  Future<PetSubmissionResult> addPet(
    String name,
    double age,
    String description, {
    String? ageDisplay,
    double? latitude,
    double? longitude,
    String? locationLabel,
    bool isFree = true,
    int adoptionFeePkr = 0,
    String? feeReason,
    bool isSpecialNeeds = false,
    String? specialNeedsDetails,
  }) async {
    if (_isSubmitting) {
      return const PetSubmissionResult(
        success: false,
        message: 'Submission is already in progress.',
      );
    }

    final donorId = _globalService.getuser()?.userId;
    if (donorId == null || donorId.isEmpty) {
      return const PetSubmissionResult(
        success: false,
        message: 'Please sign in again before listing a pet.',
      );
    }
    if (!isVerificationVerified) {
      return PetSubmissionResult(
        success: false,
        message: isVerificationPending
            ? IdentityVerificationHelper.petListingPendingMessage
            : IdentityVerificationHelper.petListingUnverifiedMessage,
      );
    }
    if (!hasPhoto) {
      return const PetSubmissionResult(
        success: false,
        message: '$uploadPhotoHelperText.',
      );
    }
    if (selectedAnimalTypeId == null || selectedAnimalTypeId!.isEmpty) {
      return const PetSubmissionResult(
        success: false,
        message: 'Please select an animal type.',
      );
    }
    if ((selectedBreedName == null || selectedBreedName!.trim().isEmpty) &&
        (selectedBreedId == null || selectedBreedId!.isEmpty)) {
      return const PetSubmissionResult(
        success: false,
        message: 'Please select or add a breed.',
      );
    }

    _isSubmitting = true;
    notifyListeners();

    try {
      await loading(false);
      var addpetRes = await _apiService.addPet(PetRequest(
        donorId: donorId,
        name: name,
        animalId: selectedAnimalTypeId!,
        isLive: false,
        breedId: selectedBreedId ?? '0',
        breed: selectedBreedName,
        age: age,
        ageDisplay: ageDisplay,
        gender: gender,
        description: description,
        careProfile: careProfile,
        recognitionToken: recognitionToken,
        imagePath: path,
        imageBytes: selectedPhotoBytes,
        latitude: latitude,
        longitude: longitude,
        locationLabel: locationLabel,
        isFree: isFree,
        adoptionFeePkr: isFree ? 0 : adoptionFeePkr,
        feeReason: isFree ? null : feeReason,
        isSpecialNeeds: isSpecialNeeds,
        specialNeedsDetails: isSpecialNeeds ? specialNeedsDetails : null,
      ));

      if (addpetRes.errorCode == "PA0004") {
        PetRequest pet = addpetRes.dataAs(PetRequest.fromJson);
        String? uploadError;
        final hasStoredImageUrl =
            pet.imageUrl != null && pet.imageUrl!.trim().isNotEmpty;
        if (!hasStoredImageUrl &&
            path != null &&
            path!.trim().isNotEmpty &&
            pet.petId != null &&
            pet.petId!.isNotEmpty) {
          uploadError = await _uploadPetImage(path!, pet.petId!);
        }
        await clearDraft();
        await refreshDonorPetLists();
        return PetSubmissionResult(
          success: true,
          petId: pet.petId,
          message: uploadError == null
              ? 'Pet listed successfully!'
              : 'Pet listed, but photo upload failed: $uploadError',
        );
      }

      return PetSubmissionResult(
        success: false,
        message: extractApiErrorMessage(
          addpetRes.data,
          fallback:
              'Could not add pet. Please check your details and try again.',
        ),
      );
    } catch (e) {
      debugPrint(e.toString());
      return const PetSubmissionResult(
        success: false,
        message:
            'Could not reach the server. Please check your connection and try again.',
      );
    } finally {
      await loading(false);
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<String?> _uploadPetImage(String path, String petId) async {
    var res = await _apiService.uploadPetImage(path, petId);
    if (res.errorCode == "PA0004") {
      debugPrint(res.toString());
      return null;
    }
    return extractApiErrorMessage(
      res.data,
      fallback: 'Photo could not be uploaded.',
    );
  }

  void logout() async {
    await _startModel.logout();
  }
//<=====================================================Health information=================================================>

  String? selectedVaccinationId;
  String? selectedVaccinationName;

  List<Vaccine>? vaccines;
  Future<void> getAnimalVaccination(String? selectedAnimalTypeId) async {
    try {
      loading(true);
      if (selectedAnimalTypeId != null) {
        var res = await _apiService
            .getAnimalVaccineById(GetAnimal(id: selectedAnimalTypeId));

        if (res.errorCode == "PA0004") {
          debugPrint(res.data.toString());

          // Parse the response
          vaccines = (res.data as List)
              .map((json) => Vaccine.fromJson(json as Map<String, dynamic>))
              .toList();

          // Get all names for the dialog
          if (vaccines != null && vaccines!.isNotEmpty) {
            List<String> vaccineNames =
                vaccines!.map((a) => a.name ?? "Not Sepecified").toList();

            // Show select dialog and wait for user selection (assumed returns index)
            int? selectedIndex = await _dialogService.showSelect(
              Message(
                  description: "Please Select Animal Type",
                  items: vaccineNames),
            );

            if (selectedIndex >= 0 && selectedIndex < vaccines!.length) {
              // Assign selected animal_id
              selectedVaccinationId = vaccines![selectedIndex].vaccineId;
              selectedVaccinationName = vaccines![selectedIndex].name;
              vaccinationController =
                  TextEditingController(text: selectedVaccinationName);
            } else {
              debugPrint("No animal selected or invalid selection.");
            }
          } else {
            await _dialogService.showAlert(Message(
                description:
                    "No vaccines configured for this animal yet. Ask the administrator to add catalogue entries; leave unconfirmed details blank."));
          }
        } else {
          await _dialogService.showApiError(res.data);
        }
      } else {
        await _dialogService.showAlert(
            Message(description: "Please Select The Animal Type First"));
        loading(false);
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occured When Renew User Token", e.toString(), s);
      debugPrint(e.toString());
    } finally {
      notifyListeners();
      loading(false);
    }
  }

  String? selectedDiseaseId;
  String? selectedDiseaseName;

  List<Disease>? diseases;
  Future<void> getAnimalDiseases(String? selectedAnimalTypeId) async {
    try {
      loading(true);
      if (selectedAnimalTypeId != null) {
        var res = await _apiService
            .getAnimalDiseaseById(GetAnimal(id: selectedAnimalTypeId));

        if (res.errorCode == "PA0004") {
          debugPrint(res.data.toString());

          // Parse the response
          diseases = (res.data as List)
              .map((json) => Disease.fromJson(json as Map<String, dynamic>))
              .toList();

          // Get all names for the dialog
          if (diseases != null && diseases!.isNotEmpty) {
            List<String> diseaseNames =
                diseases!.map((a) => a.name ?? "Not Sepecified").toList();

            // Show select dialog and wait for user selection (assumed returns index)
            int? selectedIndex = await _dialogService.showSelect(
              Message(
                  description: "Please Select Disease Type",
                  items: diseaseNames),
            );

            if (selectedIndex >= 0 && selectedIndex < diseases!.length) {
              // Assign selected animal_id
              selectedDiseaseId = diseases![selectedIndex].diseaseId;
              selectedDiseaseName = diseases![selectedIndex].name;
              diseaseController =
                  TextEditingController(text: selectedDiseaseName);
            } else {
              debugPrint("No animal selected or invalid selection.");
            }
          } else {
            await _dialogService.showAlert(Message(
                description:
                    "No diseases configured for this animal yet. Leave this blank if unconfirmed."));
          }
        } else {
          await _dialogService.showApiError(res.data);
        }
      } else {
        await _dialogService.showAlert(
            Message(description: "Please Select The Animal Type First"));
        loading(false);
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occured When Renew User Token", e.toString(), s);
      debugPrint(e.toString());
    } finally {
      notifyListeners();
      loading(false);
    }
  }

  String? selectedDisabilityId;
  String? selectedDisabilityName;

  List<Disability>? disabilities;
  Future<void> getAnimalDisability(String? selectedAnimalTypeId) async {
    try {
      loading(true);
      if (selectedAnimalTypeId != null) {
        var res = await _apiService
            .getAnimalDisabilityById(GetAnimal(id: selectedAnimalTypeId));

        if (res.errorCode == "PA0004") {
          debugPrint(res.data.toString());

          // Parse the response
          disabilities = (res.data as List)
              .map((json) => Disability.fromJson(json as Map<String, dynamic>))
              .toList();

          // Get all names for the dialog
          if (disabilities != null && disabilities!.isNotEmpty) {
            List<String> diseaseNames =
                disabilities!.map((a) => a.name ?? "Not Sepecified").toList();

            // Show select dialog and wait for user selection (assumed returns index)
            int? selectedIndex = await _dialogService.showSelect(
              Message(
                  description: "Please Select Disability Type",
                  items: diseaseNames),
            );

            if (selectedIndex >= 0 && selectedIndex < disabilities!.length) {
              // Assign selected animal_id
              selectedDisabilityId = disabilities![selectedIndex].disabilityId;
              selectedDisabilityName = disabilities![selectedIndex].name;
              disabilityController =
                  TextEditingController(text: selectedDisabilityName);
            } else {
              debugPrint("No animal selected or invalid selection.");
            }
          } else {
            await _dialogService.showAlert(Message(
                description:
                    "No disabilities configured for this animal yet. Leave this blank if unconfirmed."));
          }
        } else {
          await _dialogService.showApiError(res.data);
        }
      } else {
        await _dialogService.showAlert(
            Message(description: "Please Select The Animal Type First"));
        loading(false);
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occured When Renew User Token", e.toString(), s);
      debugPrint(e.toString());
    } finally {
      notifyListeners();
      loading(false);
    }
  }

  void addDisease(String animalId) async {
    await _navigationService.pushModalBottom(Routes.disease_modal,
        data: AnimalDiseaseModal(animalId: animalId));
  }

  void addDisability(String animalId) async {
    await _navigationService.pushModalBottom(Routes.disability_modal,
        data: AnimalDisabilityModal(animalId: animalId));
  }

  void addVaccination(String animalId) async {
    await _navigationService.pushModalBottom(Routes.vaccination_modal,
        data: AnimalVaccinationModal(animalId: animalId));
  }

  Future<void> updateHealthInfo(String petId, String healthId) async {
    final saved = await _persistHealthInfo(petId,
        healthId: healthId.isEmpty ? null : healthId);
    if (saved) await _navigationService.pop();
  }

  Future<void> saveHealthInfo(String petId) async {
    final saved = await _persistHealthInfo(petId);
    if (saved) {
      await _navigationService.pushNamedAndRemoveUntil(Routes.home,
          args: TransitionType.slideTop);
    }
  }

  Future<bool> _persistHealthInfo(String petId, {String? healthId}) async {
    try {
      await loading(true, loadingText: 'Saving health details');
      final details = HealthInfoModel(
          healthId: healthId,
          petId: petId,
          vaccinationId: selectedVaccinationId,
          diseaseId: selectedDiseaseId,
          disabilityId: selectedDisabilityId);
      final res = healthId == null
          ? await _apiService.addHealthInfo(details)
          : await _apiService.updateHealth(details);
      await loading(false);
      if (res.errorCode != 'PA0004') {
        await _dialogService.showApiError(res.data);
        return false;
      }
      _dialogService.showBeautifulToast('Health details saved successfully.');
      return true;
    } catch (e, stack) {
      _globalService.logError(
          'Could not save health details', e.toString(), stack);
      _dialogService.showBeautifulToast(
          'Could not save health details. Please try again.');
      return false;
    } finally {
      await loading(false);
      notifyListeners();
    }
  }

  bool isHealthInfoReady = false;

  Future<void> setFields(PetHealthInfo info) async {
    isHealthInfoReady = false;
    notifyListeners(); // show loading UI if needed
    selectedAnimalTypeId = info.animalId;
    selectedAnimalTypeName = info.animalName;

    selectedVaccinationName = info.vaccinationName;
    selectedVaccinationId = info.vaccinationId;
    selectedDiseaseId = info.diseaseId;
    selectedDiseaseName = info.diseaseName;
    selectedDisabilityId = info.disabilityId;
    selectedDisabilityName = info.disabilityName;

    petNameController = TextEditingController(text: info.petName);
    animaltypeController = TextEditingController(text: info.animalName);
    await setControllers();

    isHealthInfoReady = true;
    notifyListeners(); // now show the updated form
  }

  bool isDeletingPet = false;

  Future<({bool success, String message})> deletePetListing(
      String petId) async {
    final trimmedId = petId.trim();
    if (trimmedId.isEmpty) {
      return (success: false, message: 'Invalid pet listing ID.');
    }
    isDeletingPet = true;
    notifyListeners();
    try {
      final res = await _apiService.deletePet(SinglePet(petId: trimmedId));
      if (res.errorCode == 'PA0004') {
        if (locator.isRegistered<MyPetsViewModel>()) {
          locator<MyPetsViewModel>().removePetById(trimmedId);
        }
        if (locator.isRegistered<HomeViewModel>()) {
          locator<HomeViewModel>().removePetById(trimmedId);
        }
        return (success: true, message: 'Pet listing deleted');
      }
      final errorMsg = extractApiErrorMessage(
        res.data,
        fallback: 'Could not delete pet listing.',
      );
      return (success: false, message: errorMsg);
    } catch (e, s) {
      _globalService.logError('Delete pet listing failed', e.toString(), s);
      return (
        success: false,
        message: 'Could not delete pet listing. Please try again.',
      );
    } finally {
      isDeletingPet = false;
      notifyListeners();
    }
  }

  Future<void> setControllers() async {
    vaccinationController =
        TextEditingController(text: selectedVaccinationName);
    diseaseController = TextEditingController(text: selectedDiseaseName);
    disabilityController = TextEditingController(text: selectedDisabilityName);
    notifyListeners();
  }
}

enum BreedConfidenceTier {
  high,
  moderate,
  low,
}

class BreedSelection {
  final String? selectedBreedId;
  final String? selectedBreedName;

  BreedSelection({this.selectedBreedId, this.selectedBreedName});
}

class AnimalSelection {
  final String? selectedAnimalId;
  final String? selectedAnimalName;

  AnimalSelection({this.selectedAnimalId, this.selectedAnimalName});
}

class AiDetectionSummary {
  final String? species;
  final String normalizedSpecies;
  final String? topBreedLabel;
  final double? topScore;
  final double dogConfidence;
  final double catConfidence;
  final double birdConfidence;
  final List<Map<String, dynamic>> topMatches;
  final bool isMixedOrUnlisted;
  final bool isConfident;
  final String? recognitionToken;
  final String? note;

  bool get isBird => normalizedSpecies == 'bird';

  const AiDetectionSummary({
    required this.species,
    required this.normalizedSpecies,
    required this.topBreedLabel,
    required this.topScore,
    this.dogConfidence = 0.0,
    this.catConfidence = 0.0,
    this.birdConfidence = 0.0,
    this.topMatches = const [],
    this.isMixedOrUnlisted = false,
    required this.isConfident,
    required this.recognitionToken,
    required this.note,
  });
}
