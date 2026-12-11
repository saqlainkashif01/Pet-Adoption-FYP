import 'dart:typed_data';

class PetRequest {
  final String donorId;
  final String name;
  final String animalId;
  final bool isLive;
  final String breedId;
  final String? breed;
  final double age;
  final String? ageDisplay;
  final String gender;
  final String description;
  final Map<String, dynamic>? careProfile;
  final String? recognitionToken;
  final String? imagePath;
  final Uint8List? imageBytes;
  final String? imageUrl;
  final double? latitude;
  final double? longitude;
  final String? locationLabel;
  final bool isFree;
  final int adoptionFeePkr;
  final String? feeReason;
  final bool isSpecialNeeds;
  final String? specialNeedsDetails;

  String? petId;

  PetRequest({
    required this.donorId,
    required this.name,
    required this.animalId,
    required this.isLive,
    required this.breedId,
    this.breed,
    required this.age,
    this.ageDisplay,
    required this.gender,
    required this.description,
    this.petId,
    this.careProfile,
    this.recognitionToken,
    this.imagePath,
    this.imageBytes,
    this.imageUrl,
    this.latitude,
    this.longitude,
    this.locationLabel,
    this.isFree = true,
    this.adoptionFeePkr = 0,
    this.feeReason,
    this.isSpecialNeeds = false,
    this.specialNeedsDetails,
  });

  factory PetRequest.fromJson(Map<String, dynamic> json) {
    return PetRequest(
      donorId: json['donor_id'].toString(),
      name: json['name'],
      animalId: (json['animal_id'] ?? json['type_id']).toString(),
      isLive: json['is_live'],
      breedId: json['breed_id'].toString(),
      breed: json['breed']?.toString(),
      age: double.tryParse(json['age']?.toString() ?? '') ?? 0,
      ageDisplay: json['age_display']?.toString(),
      gender: json['gender'],
      description: json['description'],
      petId: json['pet_id']?.toString(),
      imageUrl: (json['image_url'] ?? json['image'])?.toString(),
      latitude: json['latitude'] is num
          ? (json['latitude'] as num).toDouble()
          : double.tryParse(json['latitude']?.toString() ?? ''),
      longitude: json['longitude'] is num
          ? (json['longitude'] as num).toDouble()
          : double.tryParse(json['longitude']?.toString() ?? ''),
      locationLabel: json['location_label']?.toString() ?? json['location']?.toString(),
      isFree: json['is_free'] == null
          ? true
          : (json['is_free'] == true ||
              json['is_free'] == 1 ||
              json['is_free']?.toString().toLowerCase() == 'true' ||
              json['is_free']?.toString() == '1'),
      adoptionFeePkr: json['adoption_fee_pkr'] is num
          ? (json['adoption_fee_pkr'] as num).toInt()
          : (int.tryParse(json['adoption_fee_pkr']?.toString() ?? '') ?? 0),
      feeReason: json['fee_reason']?.toString(),
      isSpecialNeeds: json['is_special_needs'] == true ||
          json['is_special_needs'] == 1 ||
          json['is_special_needs']?.toString().toLowerCase() == 'true' ||
          json['is_special_needs']?.toString() == '1',
      specialNeedsDetails: json['special_needs_details']?.toString(),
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
      if (ageDisplay != null && ageDisplay!.trim().isNotEmpty)
        'age_display': ageDisplay!.trim(),
      'gender': gender,
      'description': description,
      if (careProfile != null) 'care_profile': careProfile,
      if (recognitionToken != null) 'recognition_token': recognitionToken,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (locationLabel != null) 'location_label': locationLabel,
      'is_free': isFree,
      'adoption_fee_pkr': isFree ? 0 : adoptionFeePkr,
      if (!isFree && feeReason != null && feeReason!.trim().isNotEmpty)
        'fee_reason': feeReason!.trim(),
      'is_special_needs': isSpecialNeeds,
      if (isSpecialNeeds &&
          specialNeedsDetails != null &&
          specialNeedsDetails!.trim().isNotEmpty)
        'special_needs_details': specialNeedsDetails!.trim(),
    };
  }
}
