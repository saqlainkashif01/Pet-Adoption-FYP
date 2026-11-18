class AdopterPreference {
  final String livingSpace;
  final int hoursAwayPerDay;
  final String activityLevel;
  final String petExperience;
  final String hasOtherPets;
  final String hasChildren;
  final String preferredSize;
  final String preferredEnergy;
  final String groomingWillingness;
  final String monthlyBudget;
  final String hasAllergies;
  final int walkTimeMinutes;
  final String noiseTolerance;
  final String preferredSpecies;

  AdopterPreference({
    required this.livingSpace,
    required this.hoursAwayPerDay,
    required this.activityLevel,
    required this.petExperience,
    required this.hasOtherPets,
    required this.hasChildren,
    required this.preferredSize,
    required this.preferredEnergy,
    required this.groomingWillingness,
    required this.monthlyBudget,
    required this.hasAllergies,
    required this.walkTimeMinutes,
    required this.noiseTolerance,
    required this.preferredSpecies,
  });

  Map<String, dynamic> toJson() => {
    'living_space': livingSpace,
    'hours_away_per_day': hoursAwayPerDay,
    'activity_level': activityLevel,
    'pet_experience': petExperience,
    'has_other_pets': hasOtherPets,
    'has_children': hasChildren,
    'preferred_size': preferredSize,
    'preferred_energy': preferredEnergy,
    'grooming_willingness': groomingWillingness,
    'monthly_budget': monthlyBudget,
    'has_allergies': hasAllergies,
    'walk_time_minutes': walkTimeMinutes,
    'noise_tolerance': noiseTolerance,
    'preferred_species': preferredSpecies,
  };

  factory AdopterPreference.fromJson(Map<String, dynamic> json) {
    return AdopterPreference(
      livingSpace: json['living_space'] ?? 'apartment',
      hoursAwayPerDay: json['hours_away_per_day'] ?? 8,
      activityLevel: json['activity_level'] ?? 'moderate',
      petExperience: json['pet_experience'] ?? 'first_time',
      hasOtherPets: json['has_other_pets'] ?? 'none',
      hasChildren: json['has_children'] ?? 'none',
      preferredSize: json['preferred_size'] ?? 'any',
      preferredEnergy: json['preferred_energy'] ?? 'any',
      groomingWillingness: json['grooming_willingness'] ?? 'moderate',
      monthlyBudget: json['monthly_budget'] ?? 'medium',
      hasAllergies: json['has_allergies'] ?? 'none',
      walkTimeMinutes: json['walk_time_minutes'] ?? 30,
      noiseTolerance: json['noise_tolerance'] ?? 'medium',
      preferredSpecies: json['preferred_species'] ?? 'any',
    );
  }
}