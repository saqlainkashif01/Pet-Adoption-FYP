import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewModel/questionnaire_view_model.dart';
import '../../custom_widgets/app_back_button.dart';
import '../../custom_widgets/custom_button.dart';
import '../../custom_widgets/pet_match_loader.dart';
import '../../custom_widgets/questionnaire_progress_bar.dart';
import '../../services/navigation_service.dart';
import '../../helpers/locator.dart';

class QuestionnaireScreen extends StatelessWidget {
  final String email;
  final String password;
  final String phoneNumber;
  final String name;
  final String location;

  const QuestionnaireScreen({
    super.key,
    this.email = '',
    this.password = '',
    this.phoneNumber = '',
    this.name = '',
    this.location = 'Default Location',
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) {
        final vm = QuestionnaireViewModel();
        if (email.isEmpty) {
          vm.loadExisting();
        }
        return vm;
      },
      child: _QuestionnaireBody(
        email: email,
        password: password,
        phoneNumber: phoneNumber,
        name: name,
        location: location,
      ),
    );
  }
}

class _QuestionnaireBody extends StatefulWidget {
  final String email;
  final String password;
  final String phoneNumber;
  final String name;
  final String location;

  const _QuestionnaireBody({
    required this.email,
    required this.password,
    required this.phoneNumber,
    required this.name,
    required this.location,
  });

  @override
  State<_QuestionnaireBody> createState() => _QuestionnaireBodyState();
}

class _QuestionnaireBodyState extends State<_QuestionnaireBody> {
  bool isSaving = false;

  static const Color espresso = Color(0xFF3D1C06);
  static const Color deepBrown = Color(0xFF5D1F00);
  static const Color warmAmber = Color(0xFFF7992C);
  static const Color darkAmber = Color(0xFFE65100);
  static const Color creamBg = Color(0xFFFFF8F2);
  static const Color cardBorder = Color(0xFFEADBCE);
  static const Color selectedBg = Color(0xFFFFF4EB);

  Future<void> _handleFinish(QuestionnaireViewModel vm) async {
    if (isSaving || vm.busy) return;
    setState(() => isSaving = true);

    try {
      bool success = false;
      if (widget.email.isNotEmpty) {
        success = await vm.submitFinalProfile(
          email: widget.email,
          password: widget.password,
          phoneNumber: widget.phoneNumber,
          name: widget.name,
          location: widget.location,
        );
      } else {
        success = await vm.submit();
      }

      if (success && mounted) {
        final scores = vm.currentCalibratedScores;
        await _showCalibratedProfileSheet(scores);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save preferences: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  Future<void> _showCalibratedProfileSheet(Map<String, int> scores) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD6C7BC),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: warmAmber.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: darkAmber,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your 6-D Compatibility Profile',
                            style: TextStyle(
                              color: espresso,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Vector calibrated & safety guardrails enabled',
                            style: TextStyle(
                              color: Color(0xFF795548),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _buildDimensionRow(
                  icon: Icons.apartment_rounded,
                  label: 'Living Space',
                  score: scores['living_space'] ?? 50,
                  description: 'Space capacity & yard fit',
                ),
                _buildDimensionRow(
                  icon: Icons.directions_run_rounded,
                  label: 'Activity',
                  score: scores['activity_level'] ?? 50,
                  description: 'Daily energy matching',
                ),
                _buildDimensionRow(
                  icon: Icons.schedule_rounded,
                  label: 'Schedule',
                  score: scores['time_availability'] ?? 50,
                  description: 'Presence & alone-time tolerance',
                ),
                _buildDimensionRow(
                  icon: Icons.verified_user_rounded,
                  label: 'Experience',
                  score: scores['experience_level'] ?? 50,
                  description: 'Handling comfort & readiness',
                ),
                _buildDimensionRow(
                  icon: Icons.savings_rounded,
                  label: 'Care Budget',
                  score: scores['care_budget'] ?? 50,
                  description: 'Maintenance & medical readiness',
                ),
                _buildDimensionRow(
                  icon: Icons.family_restroom_rounded,
                  label: 'Household Fit',
                  score: scores['household_fit'] ?? 50,
                  description: 'Kid & other pet compatibility',
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: creamBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cardBorder),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.shield_rounded, color: darkAmber, size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Hard Safety Guardrails Active: Young Kids (<10) and Pet compatibility veto protection is enabled.',
                          style: TextStyle(
                            color: deepBrown,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                CustomButton(
                  text: 'View My Best Matches',
                  backgroundcolor: espresso,
                  fontcolor: Colors.white,
                  height: 50,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    if (widget.email.isNotEmpty) {
                      Navigator.pushReplacementNamed(context, Routes.home);
                    } else {
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop(true);
                      } else {
                        locator<NavigationService>().pushNamedAndRemoveUntil(
                          Routes.home,
                          args: TransitionType.fade,
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDimensionRow({
    required IconData icon,
    required String label,
    required int score,
    required String description,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5.5),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFFF5EBE1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: deepBrown, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: espresso,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '$score%',
                      style: const TextStyle(
                        color: darkAmber,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (score / 100.0).clamp(0.0, 1.0),
                    minHeight: 5,
                    backgroundColor: const Color(0xFFEADBCE),
                    valueColor: const AlwaysStoppedAnimation<Color>(darkAmber),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<QuestionnaireViewModel>();

    return Scaffold(
      backgroundColor: creamBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: AppBackButton(
          onPressed: () {
            if (vm.currentStep > 0) {
              vm.previousStep();
            } else {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                locator<NavigationService>().pushNamedAndRemoveUntil(
                  Routes.home,
                  args: TransitionType.slideLeft,
                );
              }
            }
          },
        ),
        centerTitle: true,
        title: const Text(
          'Compatibility Assessment',
          style: TextStyle(
            color: espresso,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
      ),
      body: SafeArea(
        child: vm.busy && !isSaving
            ? const Center(
                child: PetMatchLoader(
                  message: 'Loading saved lifestyle profile...',
                ),
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        QuestionnaireProgressBar(
                          currentStep: vm.currentStep,
                          totalSteps: QuestionnaireViewModel.totalSteps,
                          activeColor: espresso,
                          inactiveColor: cardBorder,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Step ${vm.currentStep + 1} of ${QuestionnaireViewModel.totalSteps}',
                              style: const TextStyle(
                                color: espresso,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.2,
                              ),
                            ),
                            Text(
                              _getStepHeadline(vm.currentStep),
                              style: const TextStyle(
                                color: Color(0xFF795548),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: cardBorder),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: isSaving
                          ? const Center(
                              child: PetMatchLoader(
                                message: 'Calibrating 6-D Adopter Engine...',
                              ),
                            )
                          : SingleChildScrollView(
                              key: ValueKey<int>(vm.currentStep),
                              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                              child: _buildCurrentStep(vm),
                            ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: cardBorder)),
                    ),
                    child: Row(
                      children: [
                        if (vm.currentStep > 0) ...[
                          Expanded(
                            flex: 2,
                            child: SizedBox(
                              height: 50,
                              child: OutlinedButton(
                                onPressed: isSaving ? null : () => vm.previousStep(),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: cardBorder, width: 1.4),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                ),
                                child: const Text(
                                  'Back',
                                  style: TextStyle(
                                    color: espresso,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          flex: vm.currentStep > 0 ? 3 : 1,
                          child: CustomButton(
                            text: vm.currentStep == (QuestionnaireViewModel.totalSteps - 1)
                                ? 'Complete Profile'
                                : 'Next',
                            isLoading: isSaving || vm.busy,
                            backgroundcolor: espresso,
                            fontcolor: Colors.white,
                            height: 50,
                            onTap: (isSaving || vm.busy)
                                ? null
                                : () async {
                                    if (vm.currentStep ==
                                        (QuestionnaireViewModel.totalSteps - 1)) {
                                      await _handleFinish(vm);
                                    } else {
                                      vm.nextStep();
                                    }
                                  },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  String _getStepHeadline(int step) {
    switch (step) {
      case 0:
        return 'Home & Safety';
      case 1:
        return 'Lifestyle & Schedule';
      case 2:
        return 'Experience & Pets';
      default:
        return '';
    }
  }

  Widget _buildCurrentStep(QuestionnaireViewModel vm) {
    switch (vm.currentStep) {
      case 0:
        return _buildStep1(vm);
      case 1:
        return _buildStep2(vm);
      case 2:
        return _buildStep3(vm);
      default:
        return const SizedBox();
    }
  }

  // ══════════════════════════════════════════════════════════════════════
  // STEP 1: Home & Safety Environment
  // ══════════════════════════════════════════════════════════════════════
  Widget _buildStep1(QuestionnaireViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepHeader(
          title: 'Home & Safety Environment',
          subtitle:
              'Living space and household safety guardrails for kid and pet protection.',
        ),
        const SizedBox(height: 18),
        _buildSectionTitle('1. Living Space', 'Accommodates pet size and yard requirements'),
        _SelectableCard(
          title: 'Apartment / Flat',
          subtitle: 'Compact indoor space with patio or balcony',
          icon: Icons.apartment_rounded,
          selected: vm.livingSpace == 'apartment',
          onTap: () {
            vm.livingSpace = 'apartment';
            vm.notifyListeners();
          },
        ),
        _SelectableCard(
          title: 'House with Small Courtyard',
          subtitle: 'Enclosed patio or cozy yard for daily fresh air',
          icon: Icons.home_work_outlined,
          selected: vm.livingSpace == 'house_small_yard',
          onTap: () {
            vm.livingSpace = 'house_small_yard';
            vm.notifyListeners();
          },
        ),
        _SelectableCard(
          title: 'Large House with Open Yard',
          subtitle: 'Spacious fenced lawn suited for high-energy pets',
          icon: Icons.landscape_rounded,
          selected: vm.livingSpace == 'house_large_yard',
          onTap: () {
            vm.livingSpace = 'house_large_yard';
            vm.notifyListeners();
          },
        ),
        const SizedBox(height: 22),
        _buildSectionTitle('2. Children at Home', 'Applies hard safety veto for child protection'),
        _SelectableCard(
          title: 'No Children',
          subtitle: 'Adult-only or mature household',
          icon: Icons.person_outline_rounded,
          selected: vm.hasChildren == 'none',
          onTap: () {
            vm.hasChildren = 'none';
            vm.notifyListeners();
          },
        ),
        _SelectableCard(
          title: 'Older Kids (10+)',
          subtitle: 'Kids capable of gentle handling and boundaries',
          icon: Icons.family_restroom_rounded,
          selected: vm.hasChildren == 'teenagers',
          onTap: () {
            vm.hasChildren = 'teenagers';
            vm.notifyListeners();
          },
        ),
        _SelectableCard(
          title: 'Young Kids / Toddlers (<10)',
          subtitle: 'Hard Safety Veto: strictly excludes pets not good with young children',
          icon: Icons.child_care_rounded,
          isSafetyVetoBadge: true,
          selected: vm.hasChildren == 'under_5',
          onTap: () {
            vm.hasChildren = 'under_5';
            vm.notifyListeners();
          },
        ),
        const SizedBox(height: 22),
        _buildSectionTitle('3. Other Pets at Home', 'Applies social compatibility and prey-drive rules'),
        _SelectableCard(
          title: 'No Other Pets',
          subtitle: 'Pet will be the sole animal companion',
          icon: Icons.pets_outlined,
          selected: vm.hasOtherPets == 'none',
          onTap: () {
            vm.hasOtherPets = 'none';
            vm.notifyListeners();
          },
        ),
        _SelectableCard(
          title: 'Have Dogs',
          subtitle: 'Safety Guardrail: verifies dog-friendly temperament',
          icon: Icons.pets_rounded,
          selected: vm.hasOtherPets == 'dogs',
          onTap: () {
            vm.hasOtherPets = 'dogs';
            vm.notifyListeners();
          },
        ),
        _SelectableCard(
          title: 'Have Cats / Birds',
          subtitle: 'Safety Guardrail: verifies low prey drive & feline tolerance',
          icon: Icons.cruelty_free_outlined,
          selected: vm.hasOtherPets == 'cats',
          onTap: () {
            vm.hasOtherPets = 'cats';
            vm.notifyListeners();
          },
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════════
  // STEP 2: Lifestyle, Time & Budget
  // ══════════════════════════════════════════════════════════════════════
  Widget _buildStep2(QuestionnaireViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepHeader(
          title: 'Lifestyle, Time & Budget',
          subtitle:
              'Calibrates your daily activity rhythms, presence hours, and care capacity.',
        ),
        const SizedBox(height: 18),
        _buildSectionTitle('4. Activity & Exercise Level', 'Matches dog walking and play enthusiasm'),
        _SelectableCard(
          title: 'Relaxed / Indoor Lounging',
          subtitle: 'Prefers quiet downtime, short strolls, and calm companionship',
          icon: Icons.weekend_rounded,
          selected: vm.activityLevel == 'sedentary',
          onTap: () {
            vm.activityLevel = 'sedentary';
            vm.notifyListeners();
          },
        ),
        _SelectableCard(
          title: 'Moderate Daily Walks',
          subtitle: 'Enjoys 30-45 min daily walks, park trips, and interactive play',
          icon: Icons.directions_walk_rounded,
          selected: vm.activityLevel == 'moderate',
          onTap: () {
            vm.activityLevel = 'moderate';
            vm.notifyListeners();
          },
        ),
        _SelectableCard(
          title: 'High-Energy / Active Outdoors',
          subtitle: 'Loves running, hiking, agility training, and outdoor adventures',
          icon: Icons.directions_run_rounded,
          selected: vm.activityLevel == 'active',
          onTap: () {
            vm.activityLevel = 'active';
            vm.notifyListeners();
          },
        ),
        const SizedBox(height: 22),
        _buildSectionTitle('5. Daily Alone-Time Schedule', 'Evaluates pet independence and separation comfort'),
        _SelectableCard(
          title: 'Away 8+ Hours/Day',
          subtitle: 'Standard full-day commute; best with independent, self-soothing pets',
          icon: Icons.work_history_outlined,
          selected: vm.hoursAwayPerDay >= 8,
          onTap: () {
            vm.hoursAwayPerDay = 8;
            vm.notifyListeners();
          },
        ),
        _SelectableCard(
          title: '4–6 Hours Alone',
          subtitle: 'Part-time schedule or hybrid schedule with mid-day breaks',
          icon: Icons.schedule_rounded,
          selected: vm.hoursAwayPerDay == 5 || (vm.hoursAwayPerDay >= 4 && vm.hoursAwayPerDay <= 6),
          onTap: () {
            vm.hoursAwayPerDay = 5;
            vm.notifyListeners();
          },
        ),
        _SelectableCard(
          title: 'Work from Home / Mostly Present',
          subtitle: 'Regular presence throughout the day; ideal for higher-attention pets',
          icon: Icons.home_rounded,
          selected: vm.hoursAwayPerDay <= 3,
          onTap: () {
            vm.hoursAwayPerDay = 2;
            vm.notifyListeners();
          },
        ),
        const SizedBox(height: 22),
        _buildSectionTitle('6. Grooming & Care Budget', 'Financial and coat maintenance readiness'),
        _SelectableCard(
          title: 'Low Maintenance',
          subtitle: 'Standard kibble, minimal coat brushing, and routine vaccinations',
          icon: Icons.savings_outlined,
          selected: vm.careBudgetTier == 'low',
          onTap: () {
            vm.careBudgetTier = 'low';
          },
        ),
        _SelectableCard(
          title: 'Moderate Grooming & Vet Care',
          subtitle: 'Balanced budget for monthly grooming, quality food, and checkups',
          icon: Icons.health_and_safety_outlined,
          selected: vm.careBudgetTier == 'moderate',
          onTap: () {
            vm.careBudgetTier = 'moderate';
          },
        ),
        _SelectableCard(
          title: 'High Grooming / Medical Ready',
          subtitle: 'Full readiness for specialized coat grooming and senior/medical care',
          icon: Icons.medical_services_outlined,
          selected: vm.careBudgetTier == 'high',
          onTap: () {
            vm.careBudgetTier = 'high';
          },
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════════
  // STEP 3: Experience & Pet Preferences
  // ══════════════════════════════════════════════════════════════════════
  Widget _buildStep3(QuestionnaireViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepHeader(
          title: 'Experience & Pet Preferences',
          subtitle:
              'Specify your pet ownership experience and preferred species/size.',
        ),
        const SizedBox(height: 18),
        _buildSectionTitle('7. Pet Ownership Experience', 'Calibrates pet behavioral complexity'),
        _SelectableCard(
          title: 'First-Time Owner',
          subtitle: 'Needs an easy-going, gentle pet with straightforward routines',
          icon: Icons.school_outlined,
          selected: vm.petExperience == 'first_time',
          onTap: () {
            vm.petExperience = 'first_time';
            vm.notifyListeners();
          },
        ),
        _SelectableCard(
          title: 'Had Pets Before',
          subtitle: 'Familiar with feeding, basic training, and pet body language',
          icon: Icons.favorite_border_rounded,
          selected: vm.petExperience == 'some',
          onTap: () {
            vm.petExperience = 'some';
            vm.notifyListeners();
          },
        ),
        _SelectableCard(
          title: 'Experienced Handler',
          subtitle: 'Comfortable with strong breeds, behavioral training, or medical routines',
          icon: Icons.verified_user_outlined,
          selected: vm.petExperience == 'experienced',
          onTap: () {
            vm.petExperience = 'experienced';
            vm.notifyListeners();
          },
        ),
        const SizedBox(height: 22),
        _buildSectionTitle('8. Preferred Species & Size', 'Filtered and weighted in matching engine'),
        const Text(
          'Species Preference',
          style: TextStyle(
            color: espresso,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _buildCompactChip(
              label: 'Any',
              icon: Icons.all_inclusive_rounded,
              selected: vm.preferredSpecies == 'any',
              onTap: () {
                vm.preferredSpecies = 'any';
                vm.notifyListeners();
              },
            ),
            const SizedBox(width: 8),
            _buildCompactChip(
              label: 'Dog',
              icon: Icons.pets_rounded,
              selected: vm.preferredSpecies == 'dog',
              onTap: () {
                vm.preferredSpecies = 'dog';
                vm.notifyListeners();
              },
            ),
            const SizedBox(width: 8),
            _buildCompactChip(
              label: 'Cat',
              icon: Icons.cruelty_free_rounded,
              selected: vm.preferredSpecies == 'cat',
              onTap: () {
                vm.preferredSpecies = 'cat';
                vm.notifyListeners();
              },
            ),
            const SizedBox(width: 8),
            _buildCompactChip(
              label: 'Bird',
              icon: Icons.flutter_dash_rounded,
              selected: vm.preferredSpecies == 'bird',
              onTap: () {
                vm.preferredSpecies = 'bird';
                vm.notifyListeners();
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'Size Preference',
          style: TextStyle(
            color: espresso,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _buildCompactChip(
              label: 'Any',
              icon: Icons.all_inclusive_rounded,
              selected: vm.preferredSize == 'any',
              onTap: () {
                vm.preferredSize = 'any';
                vm.notifyListeners();
              },
            ),
            const SizedBox(width: 8),
            _buildCompactChip(
              label: 'Small',
              icon: Icons.crop_din_rounded,
              selected: vm.preferredSize == 'small',
              onTap: () {
                vm.preferredSize = 'small';
                vm.notifyListeners();
              },
            ),
            const SizedBox(width: 8),
            _buildCompactChip(
              label: 'Medium',
              icon: Icons.crop_square_rounded,
              selected: vm.preferredSize == 'medium',
              onTap: () {
                vm.preferredSize = 'medium';
                vm.notifyListeners();
              },
            ),
            const SizedBox(width: 8),
            _buildCompactChip(
              label: 'Large',
              icon: Icons.crop_free_rounded,
              selected: vm.preferredSize == 'large',
              onTap: () {
                vm.preferredSize = 'large';
                vm.notifyListeners();
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStepHeader({required String title, required String subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: espresso,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(
            color: Color(0xFF795548),
            fontSize: 13.5,
            height: 1.35,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title, String hint) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: espresso,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            hint,
            style: const TextStyle(
              color: Color(0xFF8D6E63),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactChip({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? selectedBg : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? darkAmber : cardBorder,
              width: selected ? 1.8 : 1.0,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: darkAmber.withValues(alpha: 0.15),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: selected ? deepBrown : const Color(0xFF8D6E63),
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? espresso : const Color(0xFF5D4037),
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectableCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final bool isSafetyVetoBadge;
  final VoidCallback onTap;

  const _SelectableCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    this.isSafetyVetoBadge = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const Color espresso = Color(0xFF3D1C06);
    const Color darkAmber = Color(0xFFE65100);
    const Color cardBorder = Color(0xFFEADBCE);
    const Color selectedBg = Color(0xFFFFF4EB);

    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: selected ? selectedBg : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? darkAmber : cardBorder,
              width: selected ? 2.0 : 1.2,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: darkAmber.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [
                    const BoxShadow(
                      color: Colors.black12,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: selected
                      ? darkAmber.withValues(alpha: 0.16)
                      : const Color(0xFFF7EFE9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: selected ? espresso : const Color(0xFF8D6E63),
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: TextStyle(
                              color: selected ? espresso : const Color(0xFF4A3428),
                              fontSize: 14.5,
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w600,
                            ),
                          ),
                        ),
                        if (isSafetyVetoBadge) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFECEB),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'SAFETY GUARD',
                              style: TextStyle(
                                color: Color(0xFFC62828),
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: selected
                            ? const Color(0xFF795548)
                            : const Color(0xFF9E897C),
                        fontSize: 12,
                        height: 1.25,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? espresso : Colors.transparent,
                  border: Border.all(
                    color: selected ? espresso : const Color(0xFFD6C7BC),
                    width: 1.8,
                  ),
                ),
                child: selected
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 15,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
