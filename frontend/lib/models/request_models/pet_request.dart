import 'dart:typed_data';

class PetRequest {
  final String donorId;
  final String name;
  final String animalId;
  final bool isLive;
  final String breedId;
  final String? breed;
  final int age;
  final String gender;
  final String description;
  final Map<String, dynamic>? careProfile;
  final String? recognitionToken;
  final String? imagePath;
  final Uint8List? imageBytes;
  final String? imageUrl;

  String? petId;

  PetRequest({
    required this.donorId,
    required this.name,
    required this.animalId,
    required this.isLive,
    required this.breedId,
    this.breed,
    required this.age,
    required this.gender,
    required this.description,
    this.petId,
    this.careProfile,
    this.recognitionToken,
    this.imagePath,
    this.imageBytes,
    this.imageUrl,
  });

  factory PetRequest.fromJson(Map<String, dynamic> json) {
    return PetRequest(
      donorId: json['donor_id'].toString(),
      name: json['name'],
      animalId: (json['animal_id'] ?? json['type_id']).toString(),
      isLive: json['is_live'],
      breedId: json['breed_id'].toString(),
      breed: json['breed']?.toString(),
      age: int.tryParse(json['age'].toString()) ?? 0,
      gender: json['gender'],
      description: json['description'],
      petId: json['pet_id']?.toString(),
      imageUrl: (json['image_url'] ?? json['image'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'donor_id': donorId,
      'name': name,
      'animal_id': animalId,
      'is_live': isLive,
      'breed_id': breedId,
      if (breed != null) 'breed': breed,
      'age': age,
      'gender': gender,
      'description': description,
      if (careProfile != null) 'care_profile': careProfile,
      if (recognitionToken != null) 'recognition_token': recognitionToken,
    };
  }
}
