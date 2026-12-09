import 'package:petadoption/helpers/api_error_helper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/request_models/delete_user.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import 'package:petadoption/viewModel/startup_viewmodel.dart';
import 'package:petadoption/views/modals/detail_modal.dart';

import '../helpers/current_location.dart';
import '../services/dialog_service.dart';
import '../services/navigation_service.dart';
import '../services/pref_service.dart';

class HomeViewModel extends BaseViewModel {
  NavigationService get _navigationService => locator<NavigationService>();
  IDialogService get _dialogService => locator<IDialogService>();
  IAPIService get _apiService => locator<IAPIService>();
  GlobalService get _globalService => locator<GlobalService>();
  StartupViewModel get _startupViewModel => locator<StartupViewModel>();
  final List<String> imagePaths = [
    'assets/carousel/carousel1.png',
    'assets/carousel/carousel2.png',
    'assets/carousel/carousel3.png',
    'assets/carousel/carousel4.png',
  ];
  bool checkVersion = true;

  HomeViewModel() {
    if (locator.isRegistered<GlobalService>()) {
      _globalService.activeRoleNotifier.addListener(_onActiveRoleChanged);
    }
  }

  void _onActiveRoleChanged() {
    getPets();
    notifyListeners();
  }

  // Get current user role
  bool get isSignedIn => _globalService.getuser()?.userId.isNotEmpty == true;
  String get userRole => (_globalService.getuser() == null ? "Guest" : _globalService.activeRole);
  bool get isDonor => userRole.toLowerCase() == 'donor';
  bool get isNgo => (_globalService.getuser()?.isNgo == true) || userRole.toLowerCase() == 'ngo';

  Future<void> logout() async {
    await _startupViewModel.logout();
  }

  List<PetResponse>? pets;
  List<String> petSelection = [];
  List<PetResponse>? filteredPets;
  bool isSearching = false;
  String searchQuery = "";
  String selectedAnimal = "";
  String selectedBreed = "";
  bool freeOnly = false;

  List<String> get availableBreeds {
    if (pets == null || pets!.isEmpty) return [];

    final candidatePets = selectedAnimal.trim().isEmpty
        ? pets!
        : pets!.where((p) =>
            p.animal?.toLowerCase() == selectedAnimal.toLowerCase());

    final breedsSet = <String>{};
    for (final pet in candidatePets) {
      final breed = pet.breed?.trim();
      if (breed != null &&
          breed.isNotEmpty &&
          breed.toLowerCase() != 'unknown' &&
          breed.toLowerCase() != 'unconfirmed' &&
          breed.toLowerCase() != 'breed unconfirmed') {
        breedsSet.add(breed);
      }
    }

    final sorted = breedsSet.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return sorted;
  }

  void _applyFilters() {
    if (pets == null) {
      filteredPets = [];
      return;
    }
    final q = searchQuery.trim().toLowerCase();
    filteredPets = pets!.where((pet) {
      final matchesSearch = q.isEmpty ||
          (pet.name?.toLowerCase().contains(q) ?? false) ||
          (pet.breed?.toLowerCase().contains(q) ?? false);
      final matchesAnimal = selectedAnimal.trim().isEmpty ||
          (pet.animal?.toLowerCase() == selectedAnimal.toLowerCase());
      final matchesBreed = selectedBreed.trim().isEmpty ||
          (pet.breed?.trim().toLowerCase() == selectedBreed.trim().toLowerCase());
      final matchesFree = !freeOnly || pet.isFreeAdoption;
      return matchesSearch && matchesAnimal && matchesBreed && matchesFree;
    }).toList();
  }

  void toggleFreeOnly() {
    freeOnly = !freeOnly;
    _applyFilters();
    notifyListeners();
  }

  void filterByBreed(String breed) {
    final clean = breed.trim();
    if (clean.isEmpty ||
        clean.toLowerCase() == 'all breeds' ||
        clean.toLowerCase() == 'all' ||
        clean.toLowerCase() == selectedBreed.toLowerCase()) {
      selectedBreed = "";
    } else {
      selectedBreed = clean;
    }
    _applyFilters();
    notifyListeners();
  }

  // Add this method to toggle search mode
  void toggleSearch() {
    isSearching = !isSearching;
    if (!isSearching) {
      // Clear search when closing
      searchQuery = "";
      _applyFilters();
    }
    notifyListeners();
  }

  // Add this method to handle search
  void searchPets(String query) {
    searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  Future<void> getPets() async {
    if (!isSignedIn) {
      pets = [];
      filteredPets = [];
      petSelection.clear();
      notifyListeners();
      return;
    }
    try {
      loading(true);
      selectedAnimal = "";
      selectedBreed = "";
      freeOnly = false;
      boolValue = false;
      petSelection.clear();
      final currentUserId = _globalService.getuser()?.userId;

      if (isDonor && currentUserId != null) {
        // Donor Mode: show only currentUser.id's listed pets
        var userPetRes = await _apiService
            .getPetByUserId(SingleUser(userId: currentUserId));
        await _globalService.getfavourites();
        if (userPetRes.errorCode == "PA0004" && userPetRes.data is List) {
          pets = (userPetRes.data as List)
              .map((json) =>
                  PetResponse.fromJson(json as Map<String, dynamic>))
              .toList();
          _applyFilters();
          for (var d in pets!) {
            final animal = d.animal;
            if (animal != null && !petSelection.contains(animal)) {
              petSelection.add(animal);
            }
          }
        } else {
          pets = [];
          filteredPets = [];
        }
      } else {
        // Adopter Mode: show all available pets EXCLUDING currentUser.id's pets
        final coords =
            await locator<CurrentLocation>().resolveReferenceCoordinates();
        var petRes = await _apiService.getPets(
          lat: coords?.latitude,
          lng: coords?.longitude,
        );
        await _globalService.getfavourites();
        if (petRes.errorCode == "PA0004") {
          pets = (petRes.data as List)
              .map((json) =>
                  PetResponse.fromJson(json as Map<String, dynamic>))
              .where((pet) =>
                  pet.isAvailable &&
                  (currentUserId == null || pet.donorId != currentUserId))
              .toList();
          _applyFilters();

          for (var d in pets!) {
            final animal = d.animal;
            if (animal != null && !petSelection.contains(animal)) {
              petSelection.add(animal);
            }
          }
        } else {
          pets = []; // Clear list on error
          filteredPets = [];
          await _dialogService.showApiError(petRes.data);
        }
      }
    } catch (e, s) {
      pets = [];
      filteredPets = [];
      _globalService.logError(
          "Error Occured When Fetching Pets", e.toString(), s);
    } finally {
      notifyListeners();
      loading(false);
    }
  }

  void unfilterAnimals() {
    selectedAnimal = "";
    selectedBreed = "";
    freeOnly = false;
    _applyFilters();
    notifyListeners();
  }

  void viewAll(bool value) {
    boolValue = value;
    if (value) {
      selectedAnimal = "";
      selectedBreed = "";
      freeOnly = false;
      _applyFilters();
    }
    notifyListeners();
  }

  void filteredSelection(String name) {
    if (name.toLowerCase() == selectedAnimal.toLowerCase()) {
      selectedAnimal = "";
      selectedBreed = "";
      _applyFilters();
      notifyListeners();
      return;
    }
    boolValue = false;
    selectedAnimal = name;
    selectedBreed = "";
    _applyFilters();
    notifyListeners();
  }

  String getSvgs(String name) {
    switch (name.toLowerCase()) {
      case "cat":
        return "assets/svg/cat.png";
      case "dog":
        return "assets/svg/dog.png";
      case "bird":
        return "assets/svg/Bird.webp";
      case "bear":
        return "assets/svg/bear.png";
      case "cow":
        return "assets/svg/cow.png";
      case "tiger":
        return "assets/svg/tiger.png";
      case "rabbit":
        return "assets/svg/rabbit.png";
      default:
        return "assets/svg/animal.png";
    }
  }

  int _tabIndex = 2;

  bool boolValue = false;
  int get tabIndex => _tabIndex;
  set tabIndex(int v) {
    _tabIndex = v;
    notifyListeners();
  }

  void removePetById(String petId) {
    pets?.removeWhere((p) => p.petId == petId);
    filteredPets?.removeWhere((p) => p.petId == petId);
    notifyListeners();
  }

  Future<void> gotoDetail(PetResponse pet) async {
    await _navigationService.pushModalBottom(Routes.detail_modal,
        data: DetailModal(pet: pet));
  }

  Future<void> onActionPressed() async {
    final preferences = locator<PrefService>();
    final loggedIn = await preferences.getBool(PrefKey.isLoggedIn);
    final token = await preferences.getString(PrefKey.token);
    if (!isSignedIn || !loggedIn || token.isEmpty) {
      _navigationService.pushNamed(Routes.login,
          data: null, args: TransitionType.slideRight);
    } else if (userRole == "Donor" || isNgo) {
      final result = await _navigationService.pushNamed(Routes.petpage,
          data: null, args: TransitionType.slideRight);
      if (result != true) {
        await refreshDonorPetLists();
      }
    } else {
      await getPets();
      // Open pet search and show available listings for the adopter.
      if (!isSearching) toggleSearch();
      viewAll(true);
    }
  }
}
