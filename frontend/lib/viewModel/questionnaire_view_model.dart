import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'base_view_model.dart';
import '../models/adopter_preference_model.dart';
import '../services/preference_service.dart';
import '../services/dialog_service.dart';
import '../helpers/locator.dart';
import 'package:petadoption/viewModel/signup_view_model.dart';

class QuestionnaireViewModel extends BaseViewModel {
  // ─── Current step ───
  int _currentStep = 0;
  int get currentStep => _currentStep;
  static const int totalSteps = 4;

  bool get isSaving => busy;

  @override
  Future<void> loading(bool state, {dynamic loadingText = 'Loading...'}) async {
    setBusy(state);
  }

  // ─── Step 1: Lifestyle ───
  String livingSpace = 'apartment';
  int hoursAwayPerDay = 8;
  String activityLevel = 'moderate';

  // ─── Step 2: Household ───
  String hasOtherPets = 'none';
  String hasChildren = 'none';
  String hasAllergies = 'none';
  String noiseTolerance = 'medium';

  // ─── Step 3: Pet Preferences ───
  String preferredSpecies = 'any'; // 'dog' | 'cat' | 'any'
  String preferredSize = 'any';
  String preferredEnergy = 'any';
  String groomingWillingness = 'moderate';
  int walkTimeMinutes = 30; // 30 minutes default

  // ─── Step 4: Experience & Budget ───
  String petExperience = 'first_time';
  String monthlyBudget = 'medium';

  // ─── Conditional logic ───
  /// Whether to show the walk-time question.
  /// Only relevant for dogs (or when user hasn't picked yet).
  bool get showWalkTimeQuestion =>
      preferredSpecies == 'dog' || preferredSpecies == 'any';

  // ─── Navigation ───
  void nextStep() {
    if (!_validateCurrentStep()) return;

    if (_currentStep < totalSteps - 1) {
      _currentStep++;
      notifyListeners();
    }
  }

  void previousStep() {
    if (_currentStep > 0) {
      _currentStep--;
      notifyListeners();
    }
  }

  void jumpToStep(int step) {
    if (step >= 0 && step < totalSteps) {
      _currentStep = step;
      notifyListeners();
    }
  }

  // ─── Validation per step ───
  bool _validateCurrentStep() {
    return true;
  }

  double get progress => (_currentStep + 1) / totalSteps;

  // ─── Multi-Step Final Submit (For Initial Sign Up) ───
  Future<bool> submitFinalProfile({
    required String email,
    required String password,
    required String phoneNumber,
    required String name,
    required String location,
  }) async {
    setBusy(true);

    try {
      final signupVm = locator<SignupViewModel>();
      bool isSignupSuccess = await signupVm.Signup(
        email,
        password,
        phoneNumber,
        name,
        fromQuestionnaire: true,
      );

      if (!isSignupSuccess) {
        setBusy(false);
        return false;
      }

      // --- 2. SAVE QUESTIONNAIRE PREFERENCES ---
      final pref = AdopterPreference(
        livingSpace: livingSpace,
        hoursAwayPerDay: hoursAwayPerDay,
        activityLevel: activityLevel,
        petExperience: petExperience,
        hasOtherPets: hasOtherPets,
        hasChildren: hasChildren,
        preferredSize: preferredSize,
        preferredEnergy: preferredEnergy,
        groomingWillingness: groomingWillingness,
        monthlyBudget: monthlyBudget,
        hasAllergies: hasAllergies,
        walkTimeMinutes: preferredSpecies == 'cat' ? 0 : walkTimeMinutes,
        noiseTolerance: noiseTolerance,
        preferredSpecies: preferredSpecies,
      );

      try {
        final res = await PreferenceService.save(pref);
        if (res['success'] == true) {
          debugPrint("✅ Preferences saved successfully!");
        }
      } catch (prefError) {
        debugPrint(
            "⚠️ Preference API error (proceeding as base user is created): $prefError");
      }

      locator<IDialogService>().showSuccess(
          text: 'Profile created! We\'ll find your perfect match.');
      reset();
      return true;
    } catch (e) {
      debugPrint("Multi-step signup error: $e");
      locator<IDialogService>()
          .showBeautifulToast('Something went wrong. Please try again.');
      return false;
    } finally {
      setBusy(false);
    }
  }

  // ─── Submit (For Editing Later) ───
  Future<bool> submit() async {
    setBusy(true);
    try {
      final pref = AdopterPreference(
        livingSpace: livingSpace,
        hoursAwayPerDay: hoursAwayPerDay,
        activityLevel: activityLevel,
        petExperience: petExperience,
        hasOtherPets: hasOtherPets,
        hasChildren: hasChildren,
        preferredSize: preferredSize,
        preferredEnergy: preferredEnergy,
        groomingWillingness: groomingWillingness,
        monthlyBudget: monthlyBudget,
        hasAllergies: hasAllergies,
        walkTimeMinutes: preferredSpecies == 'cat' ? 0 : walkTimeMinutes,
        noiseTolerance: noiseTolerance,
        preferredSpecies: preferredSpecies,
      );

      final res = await PreferenceService.save(pref);

      if (res['success'] == true) {
        return true;
      } else {
        locator<IDialogService>().showBeautifulToast(
            res['message'] ?? 'Failed to save preferences.');
        return false;
      }
    } catch (e) {
      locator<IDialogService>()
          .showBeautifulToast('Something went wrong. Please try again.');
      return false;
    } finally {
      setBusy(false);
    }
  }

  // ─── Prefill (When editing) ───
  Future<void> loadExisting() async {
    setBusy(true);
    try {
      final res = await PreferenceService.fetch();
      if (res['success'] == true && res['data'] != null) {
        final pref = AdopterPreference.fromJson(res['data']);
        livingSpace = pref.livingSpace;
        hoursAwayPerDay = pref.hoursAwayPerDay;
        activityLevel = pref.activityLevel;
        petExperience = pref.petExperience;
        hasOtherPets = pref.hasOtherPets;
        hasChildren = pref.hasChildren;
        preferredSize = pref.preferredSize;
        preferredEnergy = pref.preferredEnergy;
        groomingWillingness = pref.groomingWillingness;
        monthlyBudget = pref.monthlyBudget;
        hasAllergies = pref.hasAllergies;
        walkTimeMinutes = pref.walkTimeMinutes;
        noiseTolerance = pref.noiseTolerance;
        preferredSpecies = pref.preferredSpecies;
        notifyListeners();
      }
    } catch (_) {
      // First-time users: no data yet — silent fail
    } finally {
      setBusy(false);
    }
  }

  void reset() {
    _currentStep = 0;
    livingSpace = 'apartment';
    hoursAwayPerDay = 8;
    activityLevel = 'moderate';
    hasOtherPets = 'none';
    hasChildren = 'none';
    hasAllergies = 'none';
    noiseTolerance = 'medium';
    preferredSpecies = 'any';
    preferredSize = 'any';
    preferredEnergy = 'any';
    groomingWillingness = 'moderate';
    walkTimeMinutes = 30;
    petExperience = 'first_time';
    monthlyBudget = 'medium';
    notifyListeners();
  }
}
