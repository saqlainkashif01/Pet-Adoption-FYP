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
  final Map<String, dynamic>? lifestyleProfile;
  final Map<String, dynamic>? vector;
  final Map<String, dynamic>? scores;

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
    this.lifestyleProfile,
    this.vector,
    this.scores,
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
    if (lifestyleProfile != null) 'lifestyle_profile': lifestyleProfile,
  };

  factory AdopterPreference.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? profile;
    if (json['lifestyle_profile'] != null && json['lifestyle_profile'] is Map) {
      profile = Map<String, dynamic>.from(json['lifestyle_profile']);
    }

    return AdopterPreference(
      livingSpace: json['living_space'] ?? 'apartment',
      hoursAwayPerDay: json['hours_away_per_day'] is int
          ? json['hours_away_per_day']
          : int.tryParse('${json['hours_away_per_day']}') ?? 8,
      activityLevel: json['activity_level'] ?? 'moderate',
      petExperience: json['pet_experience'] ?? 'first_time',
      hasOtherPets: json['has_other_pets'] ?? 'none',
      hasChildren: json['has_children'] ?? 'none',
      preferredSize: json['preferred_size'] ?? 'any',
      preferredEnergy: json['preferred_energy'] ?? 'any',
      groomingWillingness: json['grooming_willingness'] ?? 'moderate',
      monthlyBudget: json['monthly_budget'] ?? 'medium',
      hasAllergies: json['has_allergies'] ?? 'none',
      walkTimeMinutes: json['walk_time_minutes'] is int
          ? json['walk_time_minutes']
          : int.tryParse('${json['walk_time_minutes']}') ?? 30,
      noiseTolerance: json['noise_tolerance'] ?? 'medium',
      preferredSpecies: json['preferred_species'] ?? 'any',
      lifestyleProfile: profile,
      vector: json['vector'] is Map
          ? Map<String, dynamic>.from(json['vector'])
          : (profile?['vector'] is Map ? Map<String, dynamic>.from(profile!['vector']) : null),
      scores: json['scores'] is Map
          ? Map<String, dynamic>.from(json['scores'])
          : (profile?['scores'] is Map ? Map<String, dynamic>.from(profile!['scores']) : null),
    );
  }

  Map<String, int> get calibratedScores {
    if (scores != null && scores!.isNotEmpty) {
      return scores!.map((k, v) => MapEntry(k, (v is num) ? v.round() : int.tryParse('$v') ?? 50));
    }
    final spaceVal = livingSpace == 'apartment' ? 0.2 : (livingSpace == 'house_large_yard' ? 1.0 : 0.6);
    final actVal = activityLevel == 'sedentary' ? 0.2 : (activityLevel == 'active' ? 1.0 : 0.6);
    final timeVal = ((1.0 - (hoursAwayPerDay / 12.0) * 0.75).clamp(0.15, 1.0));
    final expVal = petExperience == 'first_time' ? 0.2 : (petExperience == 'experienced' ? 1.0 : 0.6);
    final bMap = {'low': 0.2, 'medium': 0.6, 'high': 1.0};
    final gMap = {'low': 0.2, 'moderate': 0.6, 'high': 1.0};
    final budVal = ((bMap[monthlyBudget] ?? 0.6) + (gMap[groomingWillingness] ?? 0.6)) / 2;
    final hasKids = ['under_5', '5_12'].contains(hasChildren);
    final hasPets = ['cats', 'dogs', 'both'].contains(hasOtherPets);
    final houseVal = (hasKids && hasPets) ? 0.9 : ((hasKids || hasPets) ? 0.7 : 0.3);

    return {
      'living_space': (spaceVal * 100).round(),
      'activity_level': (actVal * 100).round(),
      'time_availability': (timeVal * 100).round(),
      'experience_level': (expVal * 100).round(),
      'care_budget': (budVal * 100).round(),
      'household_fit': (houseVal * 100).round(),
    };
  }
}