import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:petadoption/helpers/api_error_helper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/message.dart';
import 'package:petadoption/models/request_models/single_pet.dart';
import 'package:petadoption/models/response_models/animal_Type.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/services/pet_discovery_service.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import 'package:petadoption/viewModel/pet_view_model.dart';
import 'package:petadoption/views/modals/admin_modals/pet_edit_modal.dart';

import '../../models/response_models/health_info.dart';
import '../../views/modals/admin_modals/health_info_modal.dart';
import 'user_admin_view_model.dart';

class PetAdminViewModel extends BaseViewModel {
  NavigationService get _navigationService => locator<NavigationService>();
  IDialogService get _dialogService => locator<IDialogService>();
  IAPIService get _apiService => locator<IAPIService>();
  GlobalService get _globalService => locator<GlobalService>();
  PetViewModel get _petViewModel => locator<PetViewModel>();

  UserAdminViewModel get _userModel => locator<UserAdminViewModel>();
  String? path;
  Uint8List? selectedPhotoBytes;
  String? recognitionToken;
  bool isAnalyzingImage = false;
  bool isAnimalTypeLockedByAi = false;
  Future<Map<String, dynamic>> Function(XFile photo)? recognizePhotoOverride;
  PetResponse? pet;
  PetResponse? _initialPet;
  Map<String, dynamic> _initialRecognition = const {};
  List<PetResponse>? pets;
  List<PetResponse>? filteredPets;
  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  bool get isApprovedOrLiveLocked =>
      (_initialPet?.isApprovedClean ?? pet?.isApprovedClean ?? false) ||
      (_initialPet?.isLive ?? pet?.isLive ?? false);

  bool get isAnimalTypeLocked => true;

  bool get hasImage =>
      (path != null && path!.trim().isNotEmpty) ||
      selectedPhotoBytes != null ||
      (pet?.image != null && pet!.image!.trim().isNotEmpty);

  bool get isBirdDetected =>
      hasImage && (pet?.animal?.trim().toLowerCase() == 'bird');

  bool get shouldShowBirdCoverageNote {
    if (!isBirdDetected) return false;
    final matches = topVisualMatches;
    if (matches.isEmpty) {
      return path != null ||
          pet?.breed == null ||
          pet!.breed!.trim().isEmpty;
    }
    final topScore = (matches.first['score'] as num?)?.toDouble() ?? 0.0;
    return topScore < PetDiscoveryService.birdAutoFillConfidenceThreshold;
  }

  bool get isAnimalTypeDisabled => true;

  bool get isBreedDisabled =>
      !hasImage || (pet?.animal == null || pet!.animal!.trim().isEmpty);

  String? get animalTypeHelperText {
    if (!hasImage) return PetViewModel.uploadPhotoHelperText;
    if (isApprovedOrLiveLocked) return 'Species cannot be changed after approval';
    return PetViewModel.aiVerifiedCaption;
  }

  void setPet(PetResponse pet) {
    path = null;
    selectedPhotoBytes = null;
    recognitionToken = null;
    isAnalyzingImage = false;
    isAnimalTypeLockedByAi = false;
    _isSubmitting = false;
    isEdit = !isAdmin();
    _initialPet = pet;
    _initialRecognition = Map<String, dynamic>.from(pet.recognition);
    this.pet = PetResponse.fromJson({
      ...pet.toJson(),
      'care_profile': pet.careProfile,
      'recognition': pet.recognition
    });
    if (this.pet != null && this.pet!.age != null) {
      final rawStr = this.pet!.age.toString().trim();
      final parsed = int.tryParse(rawStr);
      if (parsed != null && parsed >= 0) {
        this.pet!.age = parsed;
      } else if (rawStr.isNotEmpty) {
        final lower = rawStr.toLowerCase();
        if (lower.contains('puppy') || lower.contains('kitten')) {
          this.pet!.age = 0;
        } else {
          this.pet!.age = 1;
        }
      }
    }
  }

  bool canEditPet(PetResponse value) {
    final current = _globalService.getuser();
    final role = _globalService.activeRole.toLowerCase();
    return role == 'admin' ||
        (role == 'donor' && current?.userId == value.donorId);
  }

  void removeImagePath() {
    path = null;
    selectedPhotoBytes = null;
    recognitionToken = null;
    isAnimalTypeLockedByAi = false;
    if (pet != null) {
      pet!.animal = _initialPet?.animal;
      pet!.animalId = _initialPet?.animalId;
      pet!.breed = _initialPet?.breed;
      pet!.breedId = _initialPet?.breedId;
      pet!.recognition = Map<String, dynamic>.from(_initialRecognition);
    }
    notifyListeners();
  }

  Future<void> getGender() async {
    if (pet != null) {
      pet!.gender = await _petViewModel.getGender(persistDraft: false);

      notifyListeners();
    }
  }

  Future<AnimalType?> _resolveAnimalTypeByName(String speciesName) async {
    final target = speciesName.trim().toLowerCase();
    if (target.isEmpty) return null;
    try {
      final animalRes = await _apiService.getAnimalType();
      if (animalRes.errorCode == "PA0004" && animalRes.data is List) {
        final animals = (animalRes.data as List)
            .map((json) => AnimalType.fromJson(json as Map<String, dynamic>))
            .toList();
        for (final a in animals) {
          if (a.name.trim().toLowerCase() == target) {
            return a;
          }
        }
      }
    } catch (_) {
      // Fallback to null if animal type catalogue is unavailable
    }
    return null;
  }

  Future<void> _applyDetectedAnimalAndBreed({
    required String speciesName,
    required AiDetectionSummary detection,
  }) async {
    if (pet == null) return;
    final previousAnimal = pet!.animal?.trim().toLowerCase();
    final resolvedAnimal = await _resolveAnimalTypeByName(speciesName);
    final nextName = resolvedAnimal?.name ?? _formatSpecies(speciesName);
    final nextId = resolvedAnimal?.animalId ??
        (previousAnimal == nextName.toLowerCase() ? pet!.animalId : null);

    pet!.animal = nextName;
    pet!.animalId = nextId;

    final isBird = detection.isBird || nextName.toLowerCase() == 'bird';
    final isHighConfBird = isBird &&
        (detection.topScore ?? 0.0) >=
            PetDiscoveryService.birdAutoFillConfidenceThreshold;

    if (previousAnimal != nextName.toLowerCase() ||
        (isBird && !isHighConfBird)) {
      pet!.breed = null;
      pet!.breedId = '';
    }

    if (isBird && !isHighConfBird) {
      return;
    }

    if (nextId != null && nextId.trim().isNotEmpty) {
      final availableBreeds = await _petViewModel.loadBreedsForAnimalType(
        nextId,
        animalTypeName: nextName,
      );
      final match = PetViewModel.selectInitialBreed(availableBreeds, detection);
      if (match.selectedBreedId != null || match.selectedBreedName != null) {
        pet!.breedId = match.selectedBreedId ?? '0';
        pet!.breed = match.selectedBreedName;
      }
    } else if (!isBird && detection.isMixedOrUnlisted) {
      pet!.breedId = '0';
      pet!.breed = 'Mixed Breed';
    } else if (detection.topBreedLabel != null &&
        detection.topBreedLabel!.isNotEmpty) {
      pet!.breedId = '0';
      pet!.breed = detection.topBreedLabel;
    }
  }

  /// Returns up to 3 top visual breed matches stored on [pet?.recognition].
  List<Map<String, dynamic>> get topVisualMatches {
    final raw = pet?.recognition['candidates'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .take(3)
        .toList();
  }

  /// Applies one of the top visual match chips as the selected breed while
  /// keeping [pet.animal] locked.
  Future<void> selectBreedFromMatch(Map<String, dynamic> match) async {
    if (pet == null || !isEdit) return;
    final label = match['label']?.toString().trim();
    final animalId = pet!.animalId;
    if (label == null || label.isEmpty) return;

    if (animalId != null && animalId.trim().isNotEmpty) {
      final availableBreeds = await _petViewModel.loadBreedsForAnimalType(
        animalId,
        animalTypeName: pet!.animal,
      );
      final selection = PetViewModel.findMatchingBreed(availableBreeds, label);
      pet!.breedId = selection.selectedBreedId ?? '0';
      pet!.breed = selection.selectedBreedName ?? label;
    } else {
      pet!.breedId = '0';
      pet!.breed = label;
    }
    notifyListeners();
  }

  Future<void> getBreeds() async {
    if (pet == null || isBreedDisabled) return;
    String? animalId = pet!.animalId;
    if ((animalId == null || animalId.trim().isEmpty) &&
        pet!.animal != null &&
        pet!.animal!.trim().isNotEmpty) {
      final resolved = await _resolveAnimalTypeByName(pet!.animal!);
      if (resolved != null) {
        animalId = resolved.animalId;
        pet!.animalId = animalId;
      }
    }
    BreedSelection? breed = await _petViewModel.getAnimalBreed(
      animalId,
      animalTypeName: pet!.animal,
      persistDraft: false,
    );
    if (breed == null) return;
    if (breed.selectedBreedId != null && breed.selectedBreedName != null) {
      pet!.breedId = breed.selectedBreedId!;
      pet!.breed = breed.selectedBreedName!;

      notifyListeners();
    }
  }

  void getAnimalType() async {
    if (isAnimalTypeDisabled) return;
  }

  Future<String?> updatepetImage(String petId) async {
    if (path == null) return null;
    final status = await _apiService.uploadPetImage(path!, petId);
    if (status.errorCode == 'PA0004') {
      debugPrint("Upload success: ${status.data}");
      return null;
    }
    debugPrint("Upload failed: ${status.errorCode}");
    return extractApiErrorMessage(
      status.data,
      fallback: 'Photo could not be uploaded.',
    );
  }

  Future<void> gotoEdithealth(PetResponse pet) async {
    try {
      await loading(true);
      var res =
          await _apiService.getHealthByPetId(SinglePet(petId: pet.petId ?? ""));

      if (res.errorCode == "PA0004") {
        await loading(false);
        await _navigationService.pushModalBottom(Routes.health_modal,
            data: HealthInfoModal(
              info: res.dataAs(PetHealthInfo.fromJson),
            ));
      } else {
        await loading(false);
        await _navigationService.pushModalBottom(Routes.health_modal,
            data: HealthInfoModal(
                info: PetHealthInfo(
                    petId: pet.petId ?? "", animalId: pet.animalId)));

        await _dialogService.showApiError(res.data);
      }
    } catch (e, s) {
      _globalService.logError("Error Occured", e.toString(), s);
    } finally {
      loading(false);
    }
  }

  String _formatSpecies(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed[0].toUpperCase() + trimmed.substring(1).toLowerCase();
  }

  Future<String?> validateAndSelectImage(XFile pickedFile) async {
    if (isAnalyzingImage) return null;

    final bytes = await pickedFile.readAsBytes();
    isAnalyzingImage = true;
    notifyListeners();

    try {
      final recognizer = recognizePhotoOverride ?? PetDiscoveryService.recognize;
      final result = await recognizer(pickedFile);
      final detection = PetViewModel.parseAiDetection(result);
      final isSupportedSpecies = detection.normalizedSpecies == 'dog' ||
          detection.normalizedSpecies == 'cat' ||
          detection.normalizedSpecies == 'bird';

      if (!isSupportedSpecies || !detection.isConfident) {
        return PetViewModel.unclearPhotoDialogMessage;
      }

      final listingSpecies = (pet?.animal ?? pet?.category ?? '').trim();
      if (isApprovedOrLiveLocked &&
          detection.species != null &&
          detection.species!.isNotEmpty &&
          listingSpecies.isNotEmpty &&
          detection.normalizedSpecies != listingSpecies.toLowerCase()) {
        return 'Selected image appears to be a ${_formatSpecies(detection.species!)}, which does not match this ${_formatSpecies(listingSpecies)} listing';
      }

      path = pickedFile.path;
      selectedPhotoBytes = bytes;
      recognitionToken = detection.recognitionToken;
      if (pet != null) {
        final recognitionCopy = Map<String, dynamic>.from(result)
          ..remove('recognition_token');
        if ((recognitionCopy['candidates'] as List?)?.isNotEmpty != true &&
            detection.topMatches.isNotEmpty) {
          recognitionCopy['candidates'] = detection.topMatches;
        }
        pet!.recognition = recognitionCopy;
        isAnimalTypeLockedByAi = true;

        if (!isApprovedOrLiveLocked) {
          await _applyDetectedAnimalAndBreed(
            speciesName: switch (detection.normalizedSpecies) {
              'dog' => 'Dog',
              'cat' => 'Cat',
              'bird' => 'Bird',
              _ => _formatSpecies(detection.normalizedSpecies),
            },
            detection: detection,
          );
        } else if (detection.isBird ||
            detection.topMatches.isNotEmpty ||
            detection.isMixedOrUnlisted) {
          await _applyDetectedAnimalAndBreed(
            speciesName: pet!.animal ?? listingSpecies,
            detection: detection,
          );
        }
      }
      return null;
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '').trim();
      final lower = message.toLowerCase();
      final isInvalidPhoto = lower.contains('jpeg') ||
          lower.contains('smaller than') ||
          lower.contains('could not be read') ||
          lower.contains('choose a photo');
      if (isInvalidPhoto) {
        return message;
      }
      return PetViewModel.unclearPhotoDialogMessage;
    } finally {
      isAnalyzingImage = false;
      notifyListeners();
    }
  }

  Future<String?> savePetImagePath() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 90,
    );

    if (pickedFile == null) return null;
    return validateAndSelectImage(pickedFile);
  }

  bool isActive = false;

  void setisActive(bool isActive) {
    this.isActive = isActive;
    notifyListeners();
  }

  Future<void> getPets({bool showLoader = true}) async {
    try {
      if (showLoader) loading(true);
      var petRes = await _apiService.getPets();

      if (petRes.errorCode == "PA0004") {
        pets = (petRes.data as List)
            .map((json) => PetResponse.fromJson(json as Map<String, dynamic>))
            .toList();
        if (approvalFilter != null || liveStatusFilter != null) {
          applyFilters();
        } else {
          filteredPets = List.from(pets!);
        }
      } else {
        if (showLoader) loading(false);
        await _dialogService.showApiError(petRes.data);
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occured When Renew User Token", e.toString(), s);
    } finally {
      notifyListeners();
      if (showLoader) loading(false);
    }
  }

  String? approvalFilter; // "pending", "approved", "rejected", or null for all
  String? liveStatusFilter; // "live", "not_live", or null for all

  void filterPets(String pattern) {
    if (pattern.trim().isEmpty) {
      filteredPets = List.from(pets ?? []);
    } else {
      filteredPets = pets
          ?.where(
              (u) => u.userEmail!.toLowerCase().contains(pattern.toLowerCase()))
          .toList();
    }
    notifyListeners();
  }

  void setApprovalFilter(String? filter) {
    approvalFilter = filter;
    applyFilters();
  }

  void setLiveStatusFilter(String? filter) {
    liveStatusFilter = filter;
    applyFilters();
  }

  void applyFilters() {
    filteredPets = pets?.where((pet) {
      final petApproval = (pet.isApproved ?? "").toLowerCase();
      final petLive = pet.isLive == true ? "live" : "not_live";

      final approvalMatch = approvalFilter == null || approvalFilter == ""
          ? true
          : petApproval == approvalFilter;

      final liveMatch = liveStatusFilter == null || liveStatusFilter == ""
          ? true
          : petLive == liveStatusFilter;

      return approvalMatch && liveMatch;
    }).toList();

    notifyListeners();
  }

  void resetFilters() {
    approvalFilter = null;
    liveStatusFilter = null;
    filteredPets = List.from(pets ?? []);
    notifyListeners();
  }

  void gotoEditPet(PetResponse pet) async {
    path = null;
    await _navigationService.pushModalBottom(Routes.pet_edit_modal,
        data: PetEditModal(pet: pet));
    await getPets();
  }

  Future<void> deletePet(String petId, {bool skipConfirmation = false}) async {
    final trimmedId = petId.trim();
    if (trimmedId.isEmpty) {
      await _dialogService.showAlertDialog(
        Message(description: "Invalid pet ID."),
      );
      return;
    }
    try {
      bool confirm = skipConfirmation;
      if (!confirm) {
        confirm = await _dialogService.showAlertDialog(
            Message(description: "Do you Really want to delete Pet ?"));
      }
      if (confirm) {
        loading(true, loadingText: "Deleting Pet");
        var resDelete = await _apiService.deletePet(SinglePet(petId: trimmedId));
        if (resDelete.errorCode == "PA0004") {
          _dialogService.showSuccess(text: "Deleted Pet SuccessFully");
          await getPets(showLoader: false);
        } else {
          await _dialogService.showApiError(resDelete.data);
        }
      }
    } catch (e) {
      loading(false);
      debugPrint("Error => $e");
    } finally {
      loading(false);
    }
  }

  User? getUser() {
    return _globalService.getuser();
  }

  Future<PetSubmissionResult> updatePet(
    String name,
    int age,
    String description,
    String? rejectionReason, {
    double? latitude,
    double? longitude,
    String? locationLabel,
    bool? isFree,
    int? adoptionFeePkr,
    String? feeReason,
  }) async {
    if (_isSubmitting) {
      return const PetSubmissionResult(
        success: false,
        message: 'Update is already in progress.',
      );
    }
    if (pet == null) {
      return const PetSubmissionResult(
        success: false,
        message: 'Pet details are missing.',
      );
    }
    if (!canEditPet(pet!)) {
      return const PetSubmissionResult(
        success: false,
        message: 'Only the pet owner can edit this listing.',
      );
    }
    if (!hasImage) {
      return const PetSubmissionResult(
        success: false,
        message: '${PetViewModel.uploadPhotoHelperText}.',
      );
    }

    _isSubmitting = true;
    notifyListeners();

    try {
      await loading(false);
      var updatePetrRes = await _apiService.updatePet(PetResponse(
        petId: pet!.petId,
        donorId: pet!.donorId,
        breedId: pet!.breedId,
        animalId: pet!.animalId,
        name: name,
        age: age,
        gender: pet!.gender,
        description: description,
        isApproved: isApproved,
        rejectionReason: rejectionReason,
        isLive: pet!.isLive,
        animal: pet!.animal,
        breed: pet!.breed,
        userEmail: pet!.userEmail,
        recognitionToken: recognitionToken,
        imagePath: path,
        imageBytes: selectedPhotoBytes,
        latitude: latitude ?? pet!.latitude,
        longitude: longitude ?? pet!.longitude,
        locationLabel: locationLabel ?? pet!.locationLabel,
        isFree: isFree ?? pet!.isFree,
        adoptionFeePkr: (isFree ?? pet!.isFree)
            ? 0
            : (adoptionFeePkr ?? pet!.adoptionFeePkr),
        feeReason: (isFree ?? pet!.isFree)
            ? null
            : (feeReason ?? pet!.feeReason),
      ));

      if (updatePetrRes.errorCode == "PA0004") {
        await refreshDonorPetLists();
        if (isAdmin()) {
          await getPets(showLoader: false);
        }
        final baseMsg = isAdmin()
            ? 'Pet status updated successfully!'
            : 'Pet updated successfully!';
        return PetSubmissionResult(
          success: true,
          petId: pet!.petId,
          message: baseMsg,
        );
      }

      return PetSubmissionResult(
        success: false,
        message: extractApiErrorMessage(
          updatePetrRes.data,
          fallback:
              'Could not update pet. Please check your details and try again.',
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

  void gotoPrevious() async {
    await _navigationService.pushNamedAndRemoveUntil(Routes.admin,
        args: TransitionType.slideLeft);
  }

  bool isEdit = false;
  void setEdit() {
    isEdit = !isEdit;
    notifyListeners();
  }

  void isLive() {
    if (pet != null) {
      pet!.isLive = !(pet!.isLive ?? false);
    }
    notifyListeners();
  }

  bool isAdmin() {
    return _globalService.getuser()?.role.toString().toLowerCase() == "admin";
  }

  List<String> approvalStatus = ["Approved", "Pending", "Rejected"];
  String isApproved = "Approved";

  Color getColor() {
    switch (isApproved) {
      case "Approved":
        return Colors.green;

      case "Pending":
        return Colors.grey;

      case "Rejected":
        return Colors.red;

      default:
        return Colors.grey;
    }
  }

  Future<void> getisApproved() async {
    int index = await _dialogService.showSelect(Message(
        description: "Select Status Of Application", items: approvalStatus));
    if (index != -1 && index < approvalStatus.length) {
      final previous = isApproved;
      isApproved = approvalStatus[index];
      if (previous != 'Approved' && isApproved == 'Approved' && pet != null) {
        pet!.isLive = true;
      }
      if (isApproved != 'Approved' && pet != null) pet!.isLive = false;
      notifyListeners();
    }
  }

  void userInfo(String id) async {
    _userModel.showLink(id, isAdmin: true);
  }
}
