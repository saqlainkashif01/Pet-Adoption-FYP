import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:petadoption/helpers/api_error_helper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/request_models/delete_user.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/models/response_models/stray_report.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/http_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import 'package:petadoption/viewModel/pet_view_model.dart';
import 'package:petadoption/views/modals/admin_modals/pet_edit_modal.dart';
import 'package:petadoption/views/modals/detail_modal.dart';

class MyPetsViewModel extends BaseViewModel {
  NavigationService get _navigationService => locator<NavigationService>();
  IAPIService get _apiService => locator<IAPIService>();
  GlobalService get _globalService => locator<GlobalService>();
  HttpService get _httpService => locator<HttpService>();

  List<PetResponse>? myPets;
  List<PetResponse>? filteredPets;
  List<StrayReport>? rescuedStrays;
  List<StrayReport>? filteredRescuedStrays;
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
      rescuedStrays = [];
      filteredRescuedStrays = [];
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
      } else {
        myPets = [];
      }

      await fetchRescuedStrays(notify: false);
      filterPets(searchQuery);
    } catch (e, s) {
      _globalService.logError('Failed to fetch my pets', e.toString(), s);
      myPets = [];
      filteredPets = [];
    } finally {
      loading(false);
      notifyListeners();
    }
  }

  Future<void> fetchRescuedStrays({bool notify = true}) async {
    final user = _globalService.getuser();
    if (user == null) {
      rescuedStrays = [];
      filteredRescuedStrays = [];
      if (notify) notifyListeners();
      return;
    }

    try {
      final userEmail = (user.email ?? '').trim().toLowerCase();
      final userName = (user.name ?? '').trim().toLowerCase();
      final orgName = (user.orgName ?? '').trim().toLowerCase();

      final res = await _httpService.getData('api/strays?include_all=true');
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = json.decode(res.body);
        final list = (body['data'] as List? ?? []);
        final all = list
            .map((json) => StrayReport.fromJson(json as Map<String, dynamic>))
            .toList();

        rescuedStrays = all.where((r) {
          final claimedEmail = (r.claimedByEmail ?? '').trim().toLowerCase();
          final claimedName = (r.claimedByName ?? '').trim().toLowerCase();
          final isClaimant = (userEmail.isNotEmpty && claimedEmail == userEmail) ||
              (orgName.isNotEmpty && claimedName == orgName) ||
              (userName.isNotEmpty && claimedName == userName);
          return isClaimant &&
              (r.isRescued || r.isClaimed || r.isListedForAdoption);
        }).toList();
      } else {
        rescuedStrays = [];
      }
    } catch (e) {
      rescuedStrays = [];
    }
    _applyRescuedFilter();
    if (notify) notifyListeners();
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
    } else if (statusFilter == 'Live Pets') {
      list = list
          .where((p) =>
              !p.isAdoptedClean &&
              (p.status == null || p.status!.trim().toLowerCase() != 'adopted'))
          .toList();
    } else if (statusFilter == 'Adopted Pets') {
      list = list
          .where((p) =>
              p.isAdoptedClean ||
              (p.status != null && p.status!.trim().toLowerCase() == 'adopted'))
          .toList();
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

    _applyRescuedFilter();
    notifyListeners();
  }

  void _applyRescuedFilter() {
    final q = searchQuery.trim().toLowerCase();
    final list = rescuedStrays ?? [];
    if (q.isEmpty) {
      filteredRescuedStrays = List.from(list);
    } else {
      filteredRescuedStrays = list.where((r) {
        final species = r.species.toLowerCase();
        final breed = (r.detectedBreed ?? '').toLowerCase();
        final desc = (r.description ?? '').toLowerCase();
        final loc = (r.locationLabel ?? '').toLowerCase();
        final status = r.status.toLowerCase();
        return species.contains(q) ||
            breed.contains(q) ||
            desc.contains(q) ||
            loc.contains(q) ||
            status.contains(q);
      }).toList();
    }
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

  Future<void> openListForAdoptionForm(StrayReport report) async {
    final petVm = locator<PetViewModel>();
    await petVm.prefillFromRescuedStray(report);
    final result = await _navigationService.pushNamed(
      Routes.petpage,
      args: TransitionType.fade,
      data: null,
    );
    if (result != true) {
      await refreshDonorPetLists();
    }
    await fetchMyPets();
  }

  Future<void> openEditPet(PetResponse pet,
      {bool expandCareProfile = false}) async {
    final result = await _navigationService.pushModalBottom(
      Routes.pet_edit_modal,
      data: PetEditModal(pet: pet, expandCareProfile: expandCareProfile),
    );
    if (result != true) {
      await refreshDonorPetLists();
    }
  }

  void removePetById(String petId) {
    myPets?.removeWhere((p) => p.petId == petId);
    filteredPets?.removeWhere((p) => p.petId == petId);
    notifyListeners();
  }

  Future<void> openPetDetail(PetResponse pet) async {
    await _navigationService.pushModalBottom(
      Routes.detail_modal,
      data: DetailModal(pet: pet),
    );
    await fetchMyPets();
  }

  Future<void> openRescuedStrayDetail(StrayReport report) async {
    final linkedId = report.convertedPetId?.toString();
    PetResponse? targetPet;
    if (linkedId != null && linkedId.isNotEmpty && myPets != null) {
      for (final p in myPets!) {
        if (p.petId == linkedId) {
          targetPet = p;
          break;
        }
      }
    }
    await openPetDetail(targetPet ?? report.toPetResponse());
  }
}
