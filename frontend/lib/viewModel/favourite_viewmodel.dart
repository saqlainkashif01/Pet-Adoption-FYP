import 'package:flutter/material.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/request_models/single_pet.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import '../models/request_models/favourite.dart';
import '../views/modals/detail_modal.dart';

class FavouriteViewmodel extends BaseViewModel {
  NavigationService get _navigationService => locator<NavigationService>();
  IDialogService get _dialogService => locator<IDialogService>();
  IAPIService get _apiService => locator<IAPIService>();
  GlobalService get _globalService => locator<GlobalService>();

  User? user;

  List<Favourite>? favourites;
  List<Favourite>? filteredFavourite;
  Favourite? favourite;

  final Set<String> _updating = {};
  String _filter = '';
  String _selectedSpecies = 'All';

  String get filter => _filter;
  String get selectedSpecies => _selectedSpecies;

  bool isUpdating(String petId) => _updating.contains(petId);
  bool isFavourite(String petId) => favourites?.any((fav) => fav.petId == petId) ?? false;

  Future<void> getFavourites() async {
    try {
      user = _globalService.getuser();
      if (user == null) {
        favourites = [];
        filteredFavourite = [];
        return;
      }
      final res = await _apiService.getFavourite(Favourite(userId:user!.userId));
      if (res.errorCode == 'PA0004') {
        favourites = (res.data as List).map((row) => Favourite.fromJson(row as Map<String,dynamic>)).toList();
        _applyFilters();
      }
    } catch (error,stack) {
      _globalService.logError('Could not load favourites',error.toString(),stack);
    } finally { notifyListeners(); }
  }

  Future<bool> addFavourites(String petId) async => _change(petId,remove:false);
  Future<bool> deleteFavourites(String petId) async => _change(petId,remove:true);

  Future<bool> _change(String petId,{required bool remove}) async {
    if (_updating.contains(petId)) return false;
    final current = _globalService.getuser();
    if (current == null) return false;
    _updating.add(petId);
    notifyListeners();
    try {
      final request = Favourite(userId:current.userId,petId:petId);
      final res = remove ? await _apiService.deleteFavourite(request) : await _apiService.addFavourite(request);
      if (res.errorCode != 'PA0004') {
        _dialogService.showBeautifulToast(remove ? 'Could not remove this favourite. Please try again.' : 'Could not save this pet. Please try again.');
        return false;
      }
      favourites ??= [];
      if (remove) {
        favourites!.removeWhere((fav) => fav.petId == petId);
      } else if (!isFavourite(petId)) {
        favourites!.add(res.dataAs(Favourite.fromJson));
      }
      _applyFilters();
      return true;
    } catch (error,stack) {
      _globalService.logError('Could not update favourite',error.toString(),stack);
      _dialogService.showBeautifulToast('Could not update favourites. Check your connection and try again.');
      return false;
    } finally {
      _updating.remove(petId);
      notifyListeners();
    }
  }

  void filterFavourites(String pattern) {
    _filter = pattern;
    _applyFilters();
  }

  void setSpeciesFilter(String species) {
    _selectedSpecies = species;
    _applyFilters();
  }

  void resetFilter() {
    _filter = '';
    _selectedSpecies = 'All';
    _applyFilters();
  }

  void _applyFilters() {
    final query = _filter.trim().toLowerCase();
    final species = _selectedSpecies.trim().toLowerCase();

    filteredFavourite = (favourites ?? []).where((fav) {
      final pet = fav.pet;
      if (pet == null) return false;

      final matchesName = query.isEmpty ||
          (pet.name ?? '').toLowerCase().contains(query);

      bool matchesSpecies = true;
      if (species != 'all') {
        final animal = (pet.animal ?? '').trim().toLowerCase();
        final category = (pet.category ?? '').trim().toLowerCase();
        final breed = (pet.breed ?? '').trim().toLowerCase();
        matchesSpecies = animal.contains(species) ||
            category.contains(species) ||
            breed.contains(species);
      }

      return matchesName && matchesSpecies;
    }).toList();
    notifyListeners();
  }

  Future<void> gotoDetail(PetResponse pet) async {
    try {
      loading(true, loadingText: "Gathering Pet Info");
      var res = await _apiService.getPetById(SinglePet(petId: pet.petId!));
      if (res.errorCode == "PA0004") {
        PetResponse pet = res.dataAs(PetResponse.fromJson);

        await loading(false);
        await _navigationService.pushModalBottom(Routes.detail_modal,
            data: DetailModal(pet: pet));
      }
    } catch (e) {
      loading(false);
      debugPrint(e.toString());
    } finally {
      loading(false);
    }
  }
}

