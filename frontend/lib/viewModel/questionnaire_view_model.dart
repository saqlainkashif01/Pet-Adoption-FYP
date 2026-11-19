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
  static const int totalSteps = 3;

  bool get isSaving => busy;

  @override
  Future<void> loading(bool state, {dynamic loadingText = 'Loading...'}) async {
    setBusy(state);
  }

  // ─── Step 1: Home & Safety Environment ───
  // 1. Living Space: 'apartment', 'house_small_yard', 'house_large_yard'
  String livingSpace = 'apartment';

  // 2. Children at Home: 'none' (No Children), 'teenagers' (Older Kids 10+), 'under_5' (Young Kids / Toddlers <10)
  String hasChildren = 'none';

  // 3. Other Pets at Home: 'none' (No Other Pets), 'dogs' (Have Dogs), 'cats' (Have Cats / Birds)
  String hasOtherPets = 'none';

  // ─── Step 2: Lifestyle, Time & Budget ───
  // 4. Activity & Exercise Level: 'sedentary', 'moderate', 'active'
  String activityLevel = 'moderate';

  // 5. Daily Alone-Time Schedule: 8 (Away 8+ Hours/Day), 5 (4-6 Hours Alone), 2 (Work from Home / Mostly Present)
  int hoursAwayPerDay = 5;

  // 6. Grooming & Care Budget: 'low', 'moderate', 'high'
  String _careBudgetTier = 'moderate';
  String get careBudgetTier => _careBudgetTier;
  set careBudgetTier(String tier) {
    _careBudgetTier = tier;
    if (tier == 'low') {
      monthlyBudget = 'low';
      groomingWillingness = 'low';
    } else if (tier == 'high') {
      monthlyBudget = 'high';
      groomingWillingness = 'high';
    } else {
      monthlyBudget = 'medium';
      groomingWillingness = 'moderate';
    }
    notifyListeners();
  }

  // ─── Step 3: Experience & Pet Preferences ───
  // 7. Pet Ownership Experience: 'first_time', 'some', 'experienced'
  String petExperience = 'first_time';

  // 8. Preferred Species: 'any', 'dog', 'cat', 'bird'
  String preferredSpecies = 'any';

  // Preferred Size: 'any', 'small', 'medium', 'large'
  String preferredSize = 'any';

  // ─── Backward compatibility columns ───
  String monthlyBudget = 'medium';
  String groomingWillingness = 'moderate';
  String preferredEnergy = 'any';
  String hasAllergies = 'none';
  int walkTimeMinutes = 30;
  String noiseTolerance = 'medium';

  AdopterPreference? lastCalibratedPreference;

  Map<String, int> get currentCalibratedScores {
    if (lastCalibratedPreference != null) {
      return lastCalibratedPreference!.calibratedScores;
    }
    return buildPreference().calibratedScores;
  }

  AdopterPreference buildPreference() {
    return AdopterPreference(
      livingSpace: livingSpace,
      hoursAwayPerDay: hoursAwayPerDay,
      activityLevel: activityLevel,
      petExperience: petExperience,
      hasOtherPets: hasOtherPets,
      hasChildren: hasChildren,
      preferredSize: preferredSize,
      preferredEnergy: activityLevel == 'sedentary'
          ? 'calm'
          : (activityLevel == 'active' ? 'high_energy' : 'playful'),
      groomingWillingness: groomingWillingness,
      monthlyBudget: monthlyBudget,
      hasAllergies: hasAllergies,
      walkTimeMinutes: (preferredSpecies == 'cat' || preferredSpecies == 'bird')
          ? 0
          : (activityLevel == 'sedentary'
              ? 15
              : (activityLevel == 'active' ? 60 : 30)),
      noiseTolerance: livingSpace == 'apartment' ? 'low' : 'medium',
      preferredSpecies: preferredSpecies,
      lifestyleProfile: lastCalibratedPreference?.lifestyleProfile,
      vector: lastCalibratedPreference?.vector,
      scores: lastCalibratedPreference?.scores,
    );
  }

  // ─── Navigation ───
  void nextStep() {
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

      final pref = buildPreference();
      try {
        final res = await PreferenceService.save(pref);
        if (res['success'] == true &&
            res['data'] != null &&
            res['data'] is Map) {
          lastCalibratedPreference = AdopterPreference.fromJson(
            Map<String, dynamic>.from(res['data'] as Map),
          );
        } else {
          lastCalibratedPreference = pref;
        }
        debugPrint("✅ Preferences saved successfully!");
      } catch (prefError) {
        debugPrint("⚠️ Preference API error: $prefError");
        lastCalibratedPreference = pref;
      }

      notifyListeners();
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
      final pref = buildPreference();
      final res = await PreferenceService.save(pref);

      if (res['success'] == true) {
        if (res['data'] != null && res['data'] is Map) {
          lastCalibratedPreference = AdopterPreference.fromJson(
            Map<String, dynamic>.from(res['data'] as Map),
          );
        } else {
          lastCalibratedPreference = pref;
        }
        notifyListeners();
        return true;
      } else {
        locator<IDialogService>().showBeautifulToast(
          res['message'] ?? 'Failed to save preferences.',
        );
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

        if (monthlyBudget == 'high' || groomingWillingness == 'high') {
          _careBudgetTier = 'high';
        } else if (monthlyBudget == 'low' && groomingWillingness == 'low') {
          _careBudgetTier = 'low';
        } else {
          _careBudgetTier = 'moderate';
        }

        lastCalibratedPreference = pref;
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
    hoursAwayPerDay = 5;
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
    _careBudgetTier = 'moderate';
    lastCalibratedPreference = null;
    notifyListeners();
  }
}
