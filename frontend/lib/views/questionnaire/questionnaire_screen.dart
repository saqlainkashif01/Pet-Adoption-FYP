import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewModel/questionnaire_view_model.dart';
import '../../custom_widgets/custom_button.dart';
import '../../custom_widgets/neumorphic_option_tile.dart';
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

  Future<void> _handleFinish(QuestionnaireViewModel vm) async {
    if (isSaving || vm.busy) return;
    setState(() => isSaving = true);

    try {
      if (widget.email.isNotEmpty) {
        final success = await vm.submitFinalProfile(
          email: widget.email,
          password: widget.password,
          phoneNumber: widget.phoneNumber,
          name: widget.name,
          location: widget.location,
        );

        if (success && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Lifestyle preferences saved'),
              duration: Duration(seconds: 2),
            ),
          );
          Navigator.pushReplacementNamed(context, Routes.home);
        }
      } else {
        final ok = await vm.submit();
        if (ok && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Lifestyle preferences saved'),
              duration: Duration(seconds: 2),
            ),
          );
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop(true);
          } else {
            locator<NavigationService>().pushNamedAndRemoveUntil(
              Routes.home,
              args: TransitionType.fade,
            );
          }
        }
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

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<QuestionnaireViewModel>();
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (vm.currentStep > 0) {
              vm.previousStep();
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          'Find your perfect pet',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            children: [
              QuestionnaireProgressBar(
                currentStep: vm.currentStep,
                totalSteps: QuestionnaireViewModel.totalSteps,
              ),
              const SizedBox(height: 8),
              Text(
                'Step ${vm.currentStep + 1} of ${QuestionnaireViewModel.totalSteps}',
                style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _buildStep(vm),
                ),
              ),
              const SizedBox(height: 12),
              CustomButton(
                text: vm.currentStep == (QuestionnaireViewModel.totalSteps - 1)
                    ? 'Finish'
                    : 'Next',
                isLoading: isSaving || vm.busy,
                backgroundcolor: const Color.fromARGB(255, 148, 40, 7),
                fontcolor: Colors.white,
                height: 48,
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
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep(QuestionnaireViewModel vm) {
    switch (vm.currentStep) {
      case 0:
        return _Step1(key: const ValueKey('s1'), vm: vm);
      case 1:
        return _Step2(key: const ValueKey('s2'), vm: vm);
      case 2:
        return _Step3(key: const ValueKey('s3'), vm: vm);
      case 3:
        return _Step4(key: const ValueKey('s4'), vm: vm);
      default:
        return const SizedBox();
    }
  }
}

// ────────────────────────────── STEP 1 ──────────────────────────────
class _Step1 extends StatelessWidget {
  final QuestionnaireViewModel vm;
  const _Step1({super.key, required this.vm});

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title: 'Your Lifestyle',
      subtitle: 'Helps us match a pet to your daily rhythm.',
      children: [
        _SectionLabel('Where do you live?'),
        NeumorphicOptionTile(
          label: 'Apartment',
          icon: Icons.apartment,
          selected: vm.livingSpace == 'apartment',
          onTap: () {
            vm.livingSpace = 'apartment';
            vm.notifyListeners();
          },
        ),
        NeumorphicOptionTile(
          label: 'House with small yard',
          icon: Icons.home_outlined,
          selected: vm.livingSpace == 'house_small_yard',
          onTap: () {
            vm.livingSpace = 'house_small_yard';
            vm.notifyListeners();
          },
        ),
        NeumorphicOptionTile(
          label: 'House with large yard',
          icon: Icons.house_siding,
          selected: vm.livingSpace == 'house_large_yard',
          onTap: () {
            vm.livingSpace = 'house_large_yard';
            vm.notifyListeners();
          },
        ),
        const SizedBox(height: 20),
        _SectionLabel('How active are you?'),
        NeumorphicOptionTile(
          label: 'Sedentary',
          icon: Icons.weekend,
          selected: vm.activityLevel == 'sedentary',
          onTap: () {
            vm.activityLevel = 'sedentary';
            vm.notifyListeners();
          },
        ),
        NeumorphicOptionTile(
          label: 'Moderate',
          icon: Icons.directions_walk,
          selected: vm.activityLevel == 'moderate',
          onTap: () {
            vm.activityLevel = 'moderate';
            vm.notifyListeners();
          },
        ),
        NeumorphicOptionTile(
          label: 'Active',
          icon: Icons.directions_run,
          selected: vm.activityLevel == 'active',
          onTap: () {
            vm.activityLevel = 'active';
            vm.notifyListeners();
          },
        ),
        const SizedBox(height: 20),
        _SectionLabel('Hours away from home daily: ${vm.hoursAwayPerDay}h'),
        Slider(
          value: vm.hoursAwayPerDay.toDouble(),
          min: 0,
          max: 16,
          divisions: 16,
          activeColor: const Color.fromARGB(255, 148, 40, 7),
          label: '${vm.hoursAwayPerDay}h',
          onChanged: (v) {
            vm.hoursAwayPerDay = v.round();
            vm.notifyListeners();
          },
        ),
      ],
    );
  }
}

// ────────────────────────────── STEP 2 ──────────────────────────────
class _Step2 extends StatelessWidget {
  final QuestionnaireViewModel vm;
  const _Step2({super.key, required this.vm});

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title: 'Your Household',
      subtitle: 'We\'ll make sure the pet fits your family.',
      children: [
        _SectionLabel('Other pets at home?'),
        _chips(
          context,
          ['none', 'cats', 'dogs', 'both'],
          vm.hasOtherPets,
          (v) {
            vm.hasOtherPets = v;
            vm.notifyListeners();
          },
          labels: {
            'none': 'None',
            'cats': 'Cats',
            'dogs': 'Dogs',
            'both': 'Both',
          },
        ),
        const SizedBox(height: 20),
        _SectionLabel('Children at home?'),
        _chips(
          context,
          ['none', 'under_5', '5_12', 'teenagers'],
          vm.hasChildren,
          (v) {
            vm.hasChildren = v;
            vm.notifyListeners();
          },
          labels: {
            'none': 'None',
            'under_5': 'Under 5',
            '5_12': '5–12',
            'teenagers': 'Teenagers',
          },
        ),
        const SizedBox(height: 20),
        _SectionLabel('Allergies to pets?'),
        _chips(
          context,
          ['none', 'mild', 'severe'],
          vm.hasAllergies,
          (v) {
            vm.hasAllergies = v;
            vm.notifyListeners();
          },
          labels: {
            'none': 'None',
            'mild': 'Mild',
            'severe': 'Severe',
          },
        ),
        const SizedBox(height: 20),
        _SectionLabel('Noise tolerance?'),
        _chips(
          context,
          ['low', 'medium', 'high'],
          vm.noiseTolerance,
          (v) {
            vm.noiseTolerance = v;
            vm.notifyListeners();
          },
          labels: {
            'low': 'Low',
            'medium': 'Medium',
            'high': 'High',
          },
        ),
      ],
    );
  }

  Widget _chips(
    BuildContext context,
    List<String> options,
    String current,
    Function(String) onSelect, {
    required Map<String, String> labels,
  }) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: options.map((o) {
        final selected = current == o;
        return ChoiceChip(
          label: Text(labels[o] ?? o),
          selected: selected,
          onSelected: (_) => onSelect(o),
          selectedColor: Colors.orange.shade100,
          backgroundColor: const Color.fromARGB(255, 255, 247, 240),
          side: BorderSide(
            color: selected ? Colors.orange : Colors.transparent,
            width: 1.5,
          ),
          labelStyle: TextStyle(
            color: selected ? Colors.orange.shade900 : Colors.black87,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        );
      }).toList(),
    );
  }
}

// ────────────────────────────── STEP 3 ──────────────────────────────
class _Step3 extends StatelessWidget {
  final QuestionnaireViewModel vm;
  const _Step3({super.key, required this.vm});

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title: 'Your Pet Preferences',
      subtitle: 'Tell us what you\'re looking for.',
      children: [
        _SectionLabel('Preferred species'),
        Row(
          children: [
            _SpeciesCard(
              label: 'Dog',
              emoji: '🐶',
              selected: vm.preferredSpecies == 'dog',
              onTap: () {
                vm.preferredSpecies = 'dog';
                if (vm.walkTimeMinutes == 0) vm.walkTimeMinutes = 30;
                vm.notifyListeners();
              },
            ),
            const SizedBox(width: 10),
            _SpeciesCard(
              label: 'Cat',
              emoji: '🐱',
              selected: vm.preferredSpecies == 'cat',
              onTap: () {
                vm.preferredSpecies = 'cat';
                vm.walkTimeMinutes = 0;
                vm.notifyListeners();
              },
            ),
            const SizedBox(width: 10),
            _SpeciesCard(
              label: 'Any',
              emoji: '🐾',
              selected: vm.preferredSpecies == 'any',
              onTap: () {
                vm.preferredSpecies = 'any';
                vm.notifyListeners();
              },
            ),
          ],
        ),
        const SizedBox(height: 20),
        _SectionLabel('Preferred size'),
        _inlineChips(
          context,
          ['small', 'medium', 'large', 'any'],
          vm.preferredSize,
          (v) {
            vm.preferredSize = v;
            vm.notifyListeners();
          },
        ),
        const SizedBox(height: 20),
        _SectionLabel('Preferred energy'),
        _inlineChips(
          context,
          ['calm', 'playful', 'high_energy', 'any'],
          vm.preferredEnergy,
          (v) {
            vm.preferredEnergy = v;
            vm.notifyListeners();
          },
        ),
        const SizedBox(height: 20),
        _SectionLabel('Grooming willingness'),
        _inlineChips(
          context,
          ['low', 'moderate', 'high'],
          vm.groomingWillingness,
          (v) {
            vm.groomingWillingness = v;
            vm.notifyListeners();
          },
        ),
        if (vm.showWalkTimeQuestion) ...[
          const SizedBox(height: 24),
          _SectionLabel('Daily walk time available: ${vm.walkTimeMinutes} min'),
          Slider(
            value: vm.walkTimeMinutes.toDouble().clamp(0, 180),
            min: 0,
            max: 180,
            divisions: 12,
            activeColor: const Color.fromARGB(255, 148, 40, 7),
            label: '${vm.walkTimeMinutes} min',
            onChanged: (v) {
              vm.walkTimeMinutes = v.round();
              vm.notifyListeners();
            },
          ),
          Text(
            'Cats don\'t need walks — this question is skipped for them.',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
          ),
        ],
      ],
    );
  }

  Widget _inlineChips(
    BuildContext context,
    List<String> options,
    String current,
    Function(String) onSelect,
  ) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: options.map((o) {
        final selected = current == o;
        return ChoiceChip(
          label: Text(o.replaceAll('_', ' ')),
          selected: selected,
          onSelected: (_) => onSelect(o),
          selectedColor: Colors.orange.shade100,
          backgroundColor: const Color.fromARGB(255, 255, 247, 240),
          side: BorderSide(
            color: selected ? Colors.orange : Colors.transparent,
            width: 1.5,
          ),
          labelStyle: TextStyle(
            color: selected ? Colors.orange.shade900 : Colors.black87,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        );
      }).toList(),
    );
  }
}

// ────────────────────────────── STEP 4 ──────────────────────────────
class _Step4 extends StatelessWidget {
  final QuestionnaireViewModel vm;
  const _Step4({super.key, required this.vm});

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title: 'Experience & Budget',
      subtitle: 'Almost done — just two more.',
      children: [
        _SectionLabel('Your pet experience'),
        NeumorphicOptionTile(
          label: 'First-time owner',
          icon: Icons.fiber_new,
          selected: vm.petExperience == 'first_time',
          onTap: () {
            vm.petExperience = 'first_time';
            vm.notifyListeners();
          },
        ),
        NeumorphicOptionTile(
          label: 'Some experience',
          icon: Icons.pets,
          selected: vm.petExperience == 'some',
          onTap: () {
            vm.petExperience = 'some';
            vm.notifyListeners();
          },
        ),
        NeumorphicOptionTile(
          label: 'Experienced',
          icon: Icons.workspace_premium,
          selected: vm.petExperience == 'experienced',
          onTap: () {
            vm.petExperience = 'experienced';
            vm.notifyListeners();
          },
        ),
        const SizedBox(height: 20),
        _SectionLabel('Monthly budget for pet care'),
        Row(
          children: ['low', 'medium', 'high'].map((o) {
            final selected = vm.monthlyBudget == o;
            return Expanded(
              child: GestureDetector(
                onTap: () {
                  vm.monthlyBudget = o;
                  vm.notifyListeners();
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: selected
                        ? Colors.orange.shade100
                        : const Color.fromARGB(255, 255, 247, 240),
                    border: Border.all(
                      color: selected ? Colors.orange : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      o[0].toUpperCase() + o.substring(1),
                      style: TextStyle(
                        color:
                            selected ? Colors.orange.shade900 : Colors.black87,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ────────────────────────────── SHARED ──────────────────────────────
class _StepScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;

  const _StepScaffold({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 20),
          ...children,
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
      ),
    );
  }
}

// ────────────────────── SPECIES CARD (emoji) ──────────────────────
class _SpeciesCard extends StatelessWidget {
  final String label;
  final String emoji;
  final bool selected;
  final VoidCallback onTap;

  const _SpeciesCard({
    required this.label,
    required this.emoji,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: selected
                ? Colors.orange.shade100
                : const Color.fromARGB(255, 255, 247, 240),
            border: Border.all(
              color: selected ? Colors.orange : Colors.transparent,
              width: 2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 32)),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? Colors.orange.shade900 : Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
