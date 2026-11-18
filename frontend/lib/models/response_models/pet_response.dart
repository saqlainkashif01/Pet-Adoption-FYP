import 'dart:typed_data';

class PetResponse {
  Map<String, dynamic> careProfile;
  Map<String, dynamic> recognition;
  String? petId;
  String? donorId;
  String? breedId;
  String? animalId;
  String? name;
  dynamic age; // Changed to dynamic to handle both INT and VARCHAR(50)
  String? gender;
  String? description;
  String? isApproved;
  String? rejectionReason;
  bool? isLive;
  String? createdAt;
  String? image;
  String? animal;
  String? breed;
  String? userEmail;
  String? ownerName;
  String? location;
  String? category; // Added to match your SQL schema
  String? status; // Added to match your SQL schema
  String? recognitionToken;
  String? imagePath;
  Uint8List? imageBytes;
  bool? isAdopted;

  bool get isApprovedClean {
    final raw = (isApproved ?? '').trim().toLowerCase();
    return raw == 'approved' || raw == '1' || raw == 'true';
  }

  bool get isRejectedClean {
    final raw = (isApproved ?? '').trim().toLowerCase();
    return raw == 'rejected';
  }

  bool get isAdoptedClean {
    if (isAdopted == true) return true;
    final s = (status ?? '').trim().toLowerCase();
    return s == 'adopted';
  }

  bool get isAvailable =>
      isApprovedClean &&
      isLive == true &&
      !isAdoptedClean &&
      (status == null || status?.trim().toLowerCase() == 'available');

  PetResponse({
    this.careProfile = const {},
    this.recognition = const {},
    this.petId,
    this.donorId,
    this.breedId,
    this.animalId,
    this.name,
    this.age,
    this.gender,
    this.description,
    this.isApproved,
    this.rejectionReason,
    this.isLive,
    this.createdAt,
    this.image,
    this.animal,
    this.breed,
    this.userEmail,
    this.ownerName,
    this.location,
    this.category,
    this.status,
    this.recognitionToken,
    this.imagePath,
    this.imageBytes,
    this.isAdopted,
  });

  factory PetResponse.fromJson(Map<String, dynamic> json) {
    return PetResponse(
        careProfile:
            Map<String, dynamic>.from(json['care_profile'] as Map? ?? {}),
        recognition:
            Map<String, dynamic>.from(json['recognition'] as Map? ?? {}),
        petId: json['pet_id']?.toString(),
        donorId: json['donor_id']?.toString(),
        breedId: json['breed_id']?.toString(),
        animalId: json['animal_id']?.toString(),
        name: json['name'],
        age: json['age'],
        gender: json['gender'],
        description: json['description'],
        isApproved: json['is_approved']?.toString() ?? json['status']?.toString(), // Fallback to status
        rejectionReason: json['rejection_reason'],
        isLive: json['is_live'] == null
            ? null
            : (json['is_live'] == true ||
                json['is_live'] == 1 ||
                json['is_live']?.toString().toLowerCase() == '1' ||
                json['is_live']?.toString().toLowerCase() == 'true'),
        createdAt: json['created_at'],
        image: json['image'] ??
            json['image_url'], // Support both naming conventions
        animal: json['animal'] ??
            json['category'], // Support both naming conventions
        breed: json['breed'],
        userEmail: json['user_email'],
        ownerName: json['owner_name'],
        location: json['location'],
        category: json['category'],
        status: json['status'],
        isAdopted: json['is_adopted'] == true ||
            json['is_adopted'] == 1 ||
            json['is_adopted']?.toString().toLowerCase() == '1' ||
            json['is_adopted']?.toString().toLowerCase() == 'true' ||
            (json['status']?.toString().toLowerCase() == 'adopted'));
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {};
    if (petId != null) data['pet_id'] = petId;
    if (donorId != null) data['donor_id'] = donorId;
    if (breedId != null) data['breed_id'] = breedId;
    if (animalId != null) data['animal_id'] = animalId;
    if (name != null) data['name'] = name;
    if (age != null) data['age'] = age;
    if (gender != null) data['gender'] = gender;
    if (description != null) data['description'] = description;
    if (isApproved != null) data['is_approved'] = isApproved;
    if (rejectionReason != null) data['rejection_reason'] = rejectionReason;
    if (isLive != null) data['is_live'] = isLive;
    if (createdAt != null) data['created_at'] = createdAt;
    if (image != null) data['image'] = image;
    if (animal != null) data['animal'] = animal;
    if (breed != null) data['breed'] = breed;
    if (userEmail != null) data['user_email'] = userEmail;
    if (ownerName != null) data['owner_name'] = ownerName;
    if (location != null) data['location'] = location;
    if (category != null) data['category'] = category;
    if (status != null) data['status'] = status;
    if (isAdopted != null) data['is_adopted'] = isAdopted;
    if (recognitionToken != null) data['recognition_token'] = recognitionToken;
    return data;
  }
}
