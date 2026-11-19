import 'package:flutter/material.dart';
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

  Map<String, dynamic>? matchData;
  bool matchLoading = false;
  bool questionnaireRequired = false;

  String get userRole => (_globalService.getuser() == null ? "Adopter" : _globalService.activeRole);
  bool get isNgo => (_globalService.getuser()?.isNgo == true) || userRole.toLowerCase() == 'ngo';

  Future<void> getCompatibility(String petId) async {
    if (userRole.toLowerCase() != 'adopter' && !isNgo) return;
    matchLoading = true;
    notifyListeners();
    try {
      final res = await PetDiscoveryService.petMatch(petId);
      questionnaireRequired = res['questionnaire_required'] == true;
      matchData = res['match'] as Map<String, dynamic>?;
    } catch (e) {
      debugPrint("Compatibility error: $e");
      matchData = null;
    } finally {
      matchLoading = false;
      notifyListeners();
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

  Future<void> getHealthInfo(String petId) async {
    pethealth = null;
    var res = await _apiService.getHealthByPetId(SinglePet(petId: petId));
    if (res.errorCode == "PA0004") {
      pethealth = res.dataAs(PetHealthInfo.fromJson);
      notifyListeners();
    }
  }

  PetHealthInfo? pethealth;
  Future<void> getData(PetResponse pet) async {
    this.pet = pet;
    isFavourite = isfavourite();
    getHealthInfo(pet.petId ?? "");
    if (pet.petId != null) {
      getCompatibility(pet.petId!);
    }
    user = null;
    await getUser(pet.donorId);
  }

  void gotoMessage() async {
    final currentUserId = _globalService.getuser()?.userId;
    if (pet?.donorId != null && pet?.donorId == currentUserId) {
      _dialogService
          .showBeautifulToast('You cannot start a chat on your own listing.');
      return;
    }
    if (user == null) {
      _dialogService.showBeautifulToast(
          'Could not load the donor. Reopen this pet and try again.');
      return;
    }
    await messageViewmodel.gotoMessagePage(MessageInfo(
      userId: user!.userId,
      name: user!.name,
      email: user!.name ?? user!.email,
      petId: pet?.petId,
      petName: pet?.name,
      petImage: pet?.image,
      donorId: pet?.donorId,
      adopterId: currentUserId,
      role: 'adopter',
    ));
  }

  bool isfavourite() {
    return _globalService.favouriteViewmodel.isFavourite(pet!.petId ?? "");
  }

  bool favoriteBusy = false;
  Future<void> addFavourite() => _changeFavourite(remove:false);
  Future<void> removeFavourite() => _changeFavourite(remove:true);
  Future<void> _changeFavourite({required bool remove}) async {
    final currentUserId = _globalService.getuser()?.userId;
    if (!remove && pet?.donorId != null && pet?.donorId == currentUserId) {
      _dialogService
          .showBeautifulToast('You cannot favorite your own listing.');
      return;
    }
    if(favoriteBusy || pet?.petId==null)return;
    favoriteBusy=true;
    notifyListeners();
    try {
      if(remove) {
        await _globalService.favouriteViewmodel.deleteFavourites(pet!.petId!);
      } else {
        await _globalService.favouriteViewmodel.addFavourites(pet!.petId!);
      }
      if (pet?.petId != null && (userRole.toLowerCase() == 'adopter' || isNgo)) {
        getCompatibility(pet!.petId!);
      }
    } finally {
      isFavourite=isfavourite();
      favoriteBusy=false;
      notifyListeners();
    }
  }

  Future<void> getUser(String? donorId) async {
    if (donorId != null && donorId.isNotEmpty) {
      var userRes = await _apiService.getUserinfo(SingleUser(userId: donorId));

      if (userRes.errorCode == "PA0004") {
        user = userRes.dataAs(User.fromJson);
        notifyListeners();
      } else {
        await _dialogService.showApiError(userRes.data);
      }
    }
  }
}
