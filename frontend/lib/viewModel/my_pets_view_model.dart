import 'package:flutter/material.dart';
import 'package:petadoption/helpers/api_error_helper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/request_models/delete_user.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import 'package:petadoption/views/modals/admin_modals/pet_edit_modal.dart';
import 'package:petadoption/views/modals/detail_modal.dart';

class MyPetsViewModel extends BaseViewModel {
  NavigationService get _navigationService => locator<NavigationService>();
  IAPIService get _apiService => locator<IAPIService>();
  GlobalService get _globalService => locator<GlobalService>();

  List<PetResponse>? myPets;
  List<PetResponse>? filteredPets;
  String searchQuery = '';
  String statusFilter = 'All Pets';

  Color getStatusColor(String? status) {
    final s = (status ?? '').trim().toLowerCase();
    switch (s) {
      case 'approved':
      case '1':
      case 'true':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'pending':
      case '0':
      case 'false':
      default:
        return Colors.orange;
    }
  }

  Future<void> fetchMyPets() async {
    final user = _globalService.getuser();
    if (user?.userId == null || user!.userId.isEmpty) {
      myPets = [];
      filteredPets = [];
      notifyListeners();
      return;
    }

    try {
      loading(true);
      final res =
          await _apiService.getPetByUserId(SingleUser(userId: user.userId));
      if (res.errorCode == 'PA0004' && res.data is List) {
        myPets = (res.data as List)
            .map((json) => PetResponse.fromJson(json as Map<String, dynamic>))
            .toList();
        filterPets(searchQuery);
      } else {
        myPets = [];
        filteredPets = [];
      }
    } catch (e, s) {
      _globalService.logError('Failed to fetch my pets', e.toString(), s);
      myPets = [];
      filteredPets = [];
    } finally {
      loading(false);
      notifyListeners();
    }
  }

  void setStatusFilter(String filter) {
    statusFilter = filter;
    filterPets(searchQuery);
  }

  void filterPets(String query) {
    searchQuery = query;
    var list = myPets ?? [];

    if (statusFilter == 'Listed Pets') {
      list = list
          .where((p) =>
              !p.isAdoptedClean &&
              (p.isLive == true ||
                  p.isAvailable ||
                  (p.status != null &&
                      p.status!.toLowerCase() == 'available') ||
                  !p.isRejectedClean))
          .toList();
    } else if (statusFilter == 'Adopted Pets') {
      list = list.where((p) => p.isAdoptedClean).toList();
    }

    if (query.trim().isEmpty) {
      filteredPets = List.from(list);
    } else {
      final q = query.toLowerCase();
      filteredPets = list.where((p) {
        final name = p.name?.toLowerCase() ?? '';
        final breed = p.breed?.toLowerCase() ?? '';
        final animal = p.animal?.toLowerCase() ?? '';
        return name.contains(q) || breed.contains(q) || animal.contains(q);
      }).toList();
    }
    notifyListeners();
  }

  Future<void> openAddPet() async {
    final result = await _navigationService.pushNamed(
      Routes.petpage,
      args: TransitionType.fade,
      data: null,
    );
    if (result != true) {
      await refreshDonorPetLists();
    }
  }

  Future<void> openEditPet(PetResponse pet) async {
    final result = await _navigationService.pushModalBottom(
      Routes.pet_edit_modal,
      data: PetEditModal(pet: pet),
    );
    if (result != true) {
      await refreshDonorPetLists();
    }
  }

  Future<void> openPetDetail(PetResponse pet) async {
    await _navigationService.pushModalBottom(
      Routes.detail_modal,
      data: DetailModal(pet: pet),
    );
    await fetchMyPets();
  }
}
