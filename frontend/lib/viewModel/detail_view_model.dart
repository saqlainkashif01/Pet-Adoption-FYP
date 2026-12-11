import 'package:flutter/material.dart';
import 'package:petadoption/helpers/current_location.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/request_models/single_pet.dart';
import 'package:petadoption/models/response_models/health_info.dart';
import 'package:petadoption/models/response_models/message_info.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import 'package:petadoption/viewModel/message_view_model.dart';
import 'package:petadoption/views/modals/admin_modals/health_info_modal.dart';

import '../models/hive_models/user.dart';
import '../models/request_models/delete_user.dart';
import '../services/dialog_service.dart';
import '../services/global_service.dart';
import '../services/navigation_service.dart';
import '../services/pet_discovery_service.dart';

class DetailViewModel extends BaseViewModel {
  NavigationService get _navigationService => locator<NavigationService>();
  IDialogService get _dialogService => locator<IDialogService>();
  IAPIService get _apiService => locator<IAPIService>();
  GlobalService get _globalService => locator<GlobalService>();

  MessageViewModel get messageViewmodel => locator<MessageViewModel>();
  PetResponse? pet;
  bool isFavourite = false;
  User? user;
  bool isLoading = true;

  Map<String, dynamic>? matchData;
  bool matchLoading = false;
  bool questionnaireRequired = false;

  int _activeRequestId = 0;
  String? _activePetId;
  String? loadedDetailPetId;
  String? loadedHealthPetId;
  String? loadedMatchPetId;
  String? loadedUserPetId;

  String _normalizePetId(String? petId) => (petId ?? '').trim();

  bool isForPet(PetResponse targetPet) {
    final targetId = _normalizePetId(targetPet.petId);
    if (targetId.isEmpty) {
      return _activePetId == '' && pet != null;
    }
    return _activePetId == targetId && _normalizePetId(pet?.petId) == targetId;
  }

  void prepareForPet(PetResponse initialPet, {bool notify = true}) {
    _activeRequestId++;
    final targetId = _normalizePetId(initialPet.petId);
    _activePetId = targetId;
    pet = initialPet;
    user = null;
    pethealth = null;
    matchData = null;
    questionnaireRequired = false;
    loadedDetailPetId = null;
    loadedHealthPetId = null;
    loadedMatchPetId = null;
    loadedUserPetId = null;
    isLoading = true;
    matchLoading = userRole.toLowerCase() == 'adopter' &&
        !isNgo &&
        targetId.isNotEmpty;
    isFavourite = isfavourite();
    if (notify) {
      notifyListeners();
    }
  }

  void resetIfMatches(String? closingPetId) {
    final normalizedClosing = _normalizePetId(closingPetId);
    if (normalizedClosing.isNotEmpty && _activePetId != normalizedClosing) {
      return;
    }
    _activeRequestId++;
    _activePetId = null;
    pet = null;
    user = null;
    pethealth = null;
    matchData = null;
    questionnaireRequired = false;
    loadedDetailPetId = null;
    loadedHealthPetId = null;
    loadedMatchPetId = null;
    loadedUserPetId = null;
    isFavourite = false;
    isLoading = true;
    matchLoading = false;
  }

  String get userRole => (_globalService.getuser() == null ? "Adopter" : _globalService.activeRole);
  bool get isNgo => (_globalService.getuser()?.isNgo == true) || userRole.toLowerCase() == 'ngo';

  Future<void> getCompatibility(String petId, {int? requestId}) async {
    if (userRole.toLowerCase() != 'adopter' || isNgo) return;
    final reqId = requestId ?? _activeRequestId;
    final normalizedId = _normalizePetId(petId);
    if (normalizedId.isEmpty) return;

    matchLoading = true;
    matchData = null;
    loadedMatchPetId = null;
    questionnaireRequired = false;
    Future.microtask(() {
      if (reqId == _activeRequestId) notifyListeners();
    });

    try {
      final res = await PetDiscoveryService.petMatch(normalizedId);
      if (reqId != _activeRequestId || _activePetId != normalizedId) return;
      questionnaireRequired = res['questionnaire_required'] == true;
      matchData = res['match'] as Map<String, dynamic>?;
      loadedMatchPetId = normalizedId;
    } catch (e) {
      debugPrint("Compatibility error: $e");
      if (reqId == _activeRequestId) {
        matchData = null;
        loadedMatchPetId = normalizedId;
      }
    } finally {
      if (reqId == _activeRequestId) {
        matchLoading = false;
        notifyListeners();
      }
    }
  }

  void goBack() async {
    await _navigationService.pushNamedAndRemoveUntil(Routes.home,
        args: TransitionType.slideLeft);
  }

  Future<void> gotoEdithealth(PetHealthInfo health) async {
    try {
      await _navigationService.pushModalBottom(Routes.health_modal,
          data: HealthInfoModal(
            info: health,
          ));
    } catch (e, s) {
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
    }
  }

  PetHealthInfo? pethealth;

  Future<void> getHealthInfo(String petId, {int? requestId}) async {
    final reqId = requestId ?? _activeRequestId;
    final normalizedId = _normalizePetId(petId);
    pethealth = null;
    loadedHealthPetId = null;
    if (normalizedId.isEmpty) return;
    try {
      final res =
          await _apiService.getHealthByPetId(SinglePet(petId: normalizedId));
      if (reqId != _activeRequestId || _activePetId != normalizedId) return;
      if (res.errorCode == "PA0004" && res.data != null) {
        pethealth = res.dataAs(PetHealthInfo.fromJson);
        loadedHealthPetId = normalizedId;
      }
    } catch (e) {
      debugPrint("Error fetching health info: $e");
      if (reqId == _activeRequestId) {
        pethealth = null;
      }
    }
  }

  void _ensureFallbackUser(String? donorId) {
    if (user != null) return;
    user = User(
      userId: donorId ?? '',
      name: pet?.ownerName ?? 'Pet owner',
      email: pet?.userEmail ?? '',
      role: 'Donor',
    );
  }

  Future<void> getUser(
    String? donorId, {
    int? requestId,
    String? expectedPetId,
  }) async {
    final reqId = requestId ?? _activeRequestId;
    final targetPetId = expectedPetId ?? _activePetId;
    if (donorId != null && donorId.trim().isNotEmpty) {
      try {
        final userRes =
            await _apiService.getUserinfo(SingleUser(userId: donorId));
        if (reqId != _activeRequestId || _activePetId != targetPetId) return;
        if (userRes.errorCode == "PA0004" && userRes.data != null) {
          user = userRes.dataAs(User.fromJson);
          loadedUserPetId = targetPetId;
          return;
        }
      } catch (e) {
        debugPrint("getUser error: $e");
      }
    }
    if (reqId != _activeRequestId || _activePetId != targetPetId) return;
    _ensureFallbackUser(donorId);
    loadedUserPetId = targetPetId;
  }

  Future<void> getData(PetResponse initialPet) async {
    prepareForPet(initialPet, notify: false);
    final int requestId = _activeRequestId;
    final String targetPetId = _normalizePetId(initialPet.petId);
    Future.microtask(() {
      if (requestId == _activeRequestId) notifyListeners();
    });

    try {
      // Ensure shared reference coordinates are resolved once (uses cached GPS
      // or saved profile coordinates without triggering a separate lookup).
      await locator<CurrentLocation>().resolveReferenceCoordinates();
      if (requestId != _activeRequestId) return;

      // 1. Initial/Primary fetch: GET /api/pet/:id
      if (targetPetId.isNotEmpty) {
        try {
          final petRes =
              await _apiService.getPetById(SinglePet(petId: targetPetId));
          if (requestId != _activeRequestId) return;
          if (petRes.errorCode == "PA0004" && petRes.data != null) {
            final fetchedPet = petRes.dataAs(PetResponse.fromJson);
            final fetchedId = _normalizePetId(fetchedPet.petId);
            if (fetchedId.isEmpty || fetchedId == targetPetId) {
              pet = fetchedPet;
              isFavourite = isfavourite();
            }
          }
        } catch (e) {
          debugPrint("Secondary pet details fetch failed gracefully: $e");
        }
        if (requestId != _activeRequestId) return;
        loadedDetailPetId = targetPetId;
        notifyListeners();
      } else {
        loadedDetailPetId = '';
      }

      final activePet = pet ?? initialPet;
      final activePetId = _normalizePetId(activePet.petId);

      // 2. Secondary fetch: Health & vaccination records
      if (activePetId.isNotEmpty) {
        try {
          await getHealthInfo(activePetId, requestId: requestId);
        } catch (e) {
          debugPrint("Health records fetch failed gracefully: $e");
          if (requestId == _activeRequestId) {
            pethealth = null;
          }
        }
        if (requestId != _activeRequestId) return;
      }

      // 3. Secondary fetch: Compatibility score
      if (activePetId.isNotEmpty) {
        try {
          await getCompatibility(activePetId, requestId: requestId);
        } catch (e) {
          debugPrint("Compatibility fetch failed gracefully: $e");
          if (requestId == _activeRequestId) {
            matchData = null;
          }
        }
        if (requestId != _activeRequestId) return;
      }

      // 4. Secondary fetch: Donor / Owner info
      final donorId = activePet.donorId;
      try {
        await getUser(
          donorId,
          requestId: requestId,
          expectedPetId: targetPetId,
        );
      } catch (e) {
        debugPrint("Donor info fetch failed gracefully: $e");
        if (requestId == _activeRequestId) {
          _ensureFallbackUser(donorId);
          loadedUserPetId = targetPetId;
        }
      }
    } catch (e) {
      debugPrint("DetailViewModel.getData error: $e");
    } finally {
      if (requestId == _activeRequestId) {
        final donorId = pet?.donorId;
        _ensureFallbackUser(donorId);
        loadedUserPetId ??= targetPetId;
        loadedDetailPetId ??= targetPetId;
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> gotoMessage() async {
    final currentUserId = _globalService.getuser()?.userId;
    if ((pet?.donorId != null && pet?.donorId == currentUserId) ||
        (pet?.ownerId != null && pet?.ownerId == currentUserId)) {
      _dialogService
          .showBeautifulToast('You cannot start a chat on your own listing.');
      return;
    }
    if (pet?.petId == null) {
      _dialogService.showBeautifulToast('Pet details unavailable.');
      return;
    }
    try {
      loading(true, loadingText: 'Opening chat...');
      final initRes = await _apiService.initiateChat(pet!.petId!);
      if (initRes.errorCode == 'PA0004' && initRes.data is Map) {
        final data = initRes.data as Map<String, dynamic>;
        final donorId = data['donor_id']?.toString() ?? data['donorId']?.toString();
        final donorName = data['donor_name']?.toString() ?? data['donorName']?.toString() ?? user?.name ?? 'Pet Owner';
        final donorEmail = data['donor_email']?.toString() ?? data['donorEmail']?.toString() ?? user?.email ?? '';
        final donorPic = data['donor_profile_image']?.toString() ?? data['donorProfileImage']?.toString();

        await messageViewmodel.gotoMessagePage(MessageInfo(
          userId: donorId ?? user?.userId ?? '',
          name: donorName,
          email: donorEmail,
          profileImage: donorPic,
          petId: pet?.petId,
          petName: data['pet_name']?.toString() ?? pet?.name,
          petImage: data['pet_image']?.toString() ?? pet?.image,
          donorId: donorId,
          adopterId: currentUserId,
          role: 'adopter',
        ));
      } else {
        final donorUser = user ?? User(
          userId: pet?.donorId ?? '',
          name: pet?.ownerName ?? 'Pet owner',
          email: pet?.userEmail ?? '',
          role: 'Donor',
        );
        await messageViewmodel.gotoMessagePage(MessageInfo(
          userId: donorUser.userId,
          name: donorUser.name,
          email: donorUser.name ?? donorUser.email,
          petId: pet?.petId,
          petName: pet?.name,
          petImage: pet?.image,
          donorId: pet?.donorId,
          adopterId: currentUserId,
          role: 'adopter',
        ));
      }
    } catch (e) {
      debugPrint('Error initiating chat: $e');
      final donorUser = user ?? User(
        userId: pet?.donorId ?? '',
        name: pet?.ownerName ?? 'Pet owner',
        email: pet?.userEmail ?? '',
        role: 'Donor',
      );
      await messageViewmodel.gotoMessagePage(MessageInfo(
        userId: donorUser.userId,
        name: donorUser.name,
        email: donorUser.name ?? donorUser.email,
        petId: pet?.petId,
        petName: pet?.name,
        petImage: pet?.image,
        donorId: pet?.donorId,
        adopterId: currentUserId,
        role: 'adopter',
      ));
    } finally {
      loading(false);
    }
  }

  bool isfavourite() {
    return _globalService.favouriteViewmodel.isFavourite(pet?.petId ?? "");
  }

  bool favoriteBusy = false;
  Future<void> addFavourite() => _changeFavourite(remove: false);
  Future<void> removeFavourite() => _changeFavourite(remove: true);
  Future<void> _changeFavourite({required bool remove}) async {
    final currentUserId = _globalService.getuser()?.userId;
    if (!remove && pet?.donorId != null && pet?.donorId == currentUserId) {
      _dialogService
          .showBeautifulToast('You cannot favorite your own listing.');
      return;
    }
    if (favoriteBusy || pet?.petId == null) return;
    favoriteBusy = true;
    notifyListeners();
    try {
      if (remove) {
        await _globalService.favouriteViewmodel.deleteFavourites(pet!.petId!);
      } else {
        await _globalService.favouriteViewmodel.addFavourites(pet!.petId!);
      }
      if (pet?.petId != null && (userRole.toLowerCase() == 'adopter' || isNgo)) {
        getCompatibility(pet!.petId!);
      }
    } finally {
      isFavourite = isfavourite();
      favoriteBusy = false;
      notifyListeners();
    }
  }
}
