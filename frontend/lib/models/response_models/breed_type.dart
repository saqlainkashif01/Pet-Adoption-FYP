class BreedType {
  final String breedId;
  final String name;
  final String? animalId;
  final String? animal;

  BreedType({
    required this.breedId,
    required this.name,
    this.animalId,
    this.animal,
  });

  factory BreedType.fromJson(Map<String, dynamic> json) {
    return BreedType(
      breedId: json['breed_id'].toString(),
      name: json['name'],
      animalId: json['animal_id']?.toString(),
      animal: json['animal']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'breed_id': breedId,
    };
  }
}
