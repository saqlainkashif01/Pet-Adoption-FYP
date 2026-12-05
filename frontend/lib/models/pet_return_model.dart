import 'package:flutter/material.dart';

class TimelineEntry {
  final String status;
  final String actorRole;
  final dynamic actorId;
  final String note;
  final String timestamp;

  const TimelineEntry({
    required this.status,
    required this.actorRole,
    this.actorId,
    required this.note,
    required this.timestamp,
  });

  factory TimelineEntry.fromJson(Map<String, dynamic> json) {
    return TimelineEntry(
      status: (json['status'] ?? '').toString(),
      actorRole: (json['actor_role'] ?? json['role'] ?? '').toString(),
      actorId: json['actor_id'],
      note: (json['note'] ?? '').toString(),
      timestamp: (json['timestamp'] ?? json['created_at'] ?? '').toString(),
    );
  }
}

class ReturnPhoto {
  final int? photoId;
  final String photoUrl;
  final String photoType;
  final String? uploadedAt;

  const ReturnPhoto({
    this.photoId,
    required this.photoUrl,
    required this.photoType,
    this.uploadedAt,
  });

  factory ReturnPhoto.fromJson(Map<String, dynamic> json) {
    return ReturnPhoto(
      photoId: json['photo_id'] is int
          ? json['photo_id']
          : int.tryParse(json['photo_id']?.toString() ?? ''),
      photoUrl: (json['photo_url'] ?? '').toString(),
      photoType: (json['photo_type'] ?? 'current_condition').toString(),
      uploadedAt: json['uploaded_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'photo_url': photoUrl,
        'photo_type': photoType,
      };
}

class RehomingListingData {
  final int? listingId;
  final int? requestId;
  final int? petId;
  final int? newPetId;
  final String listingStatus;
  final Map<String, dynamic> listingData;

  const RehomingListingData({
    this.listingId,
    this.requestId,
    this.petId,
    this.newPetId,
    this.listingStatus = 'Pending Review',
    this.listingData = const {},
  });

  factory RehomingListingData.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> parsedData = {};
    if (json['listing_data'] is Map) {
      parsedData = Map<String, dynamic>.from(json['listing_data']);
    }

    return RehomingListingData(
      listingId: json['listing_id'] is int
          ? json['listing_id']
          : int.tryParse(json['listing_id']?.toString() ?? ''),
      requestId: json['request_id'] is int
          ? json['request_id']
          : int.tryParse(json['request_id']?.toString() ?? ''),
      petId: json['pet_id'] is int
          ? json['pet_id']
          : int.tryParse(json['pet_id']?.toString() ?? ''),
      newPetId: json['new_pet_id'] is int
          ? json['new_pet_id']
          : int.tryParse(json['new_pet_id']?.toString() ?? ''),
      listingStatus: (json['listing_status'] ?? 'Pending Review').toString(),
      listingData: parsedData,
    );
  }
}

class SafeAdopter {
  final int? userId;
  final String name;
  final String? profileImage;

  const SafeAdopter({
    this.userId,
    required this.name,
    this.profileImage,
  });

  factory SafeAdopter.fromJson(Map<String, dynamic> json) {
    return SafeAdopter(
      userId: json['user_id'] is int
          ? json['user_id']
          : int.tryParse(json['user_id']?.toString() ?? ''),
      name: (json['name'] ?? 'Adopter').toString(),
      profileImage: json['profile_image']?.toString(),
    );
  }
}

class PetReturnRequest {
  final int requestId;
  final int petId;
  final int? originalAdoptionId;
  final int currentAdopterId;
  final int originalDonorId;
  final String requestType; // 'return_to_donor' or 'public_rehoming'
  final String reason;
  final String description;
  final String? additionalInfo;
  final String status;
  final String? donorResponse;
  final String? donorResponseNote;
  final String? adminNotes;
  final bool adminHandoverConfirmation;
  final bool handoverConfirmedByAdopter;
  final bool handoverConfirmedByReceiver;
  final String createdAt;
  final List<TimelineEntry> statusTimeline;
  final List<ReturnPhoto> photos;
  final RehomingListingData? rehomingListing;

  // Pet summary details
  final String petName;
  final String species;
  final String breed;
  final String age;
  final String gender;
  final String petImage;
  final String petStatus;

  // Donor summary details
  final String? donorName;
  final String? donorEmail;

  // Adopter summary (privacy-safe, NO CNIC/address)
  final SafeAdopter? adopter;

  const PetReturnRequest({
    required this.requestId,
    required this.petId,
    this.originalAdoptionId,
    required this.currentAdopterId,
    required this.originalDonorId,
    required this.requestType,
    required this.reason,
    required this.description,
    this.additionalInfo,
    required this.status,
    this.donorResponse,
    this.donorResponseNote,
    this.adminNotes,
    this.adminHandoverConfirmation = false,
    this.handoverConfirmedByAdopter = false,
    this.handoverConfirmedByReceiver = false,
    required this.createdAt,
    this.statusTimeline = const [],
    this.photos = const [],
    this.rehomingListing,
    required this.petName,
    required this.species,
    required this.breed,
    required this.age,
    required this.gender,
    required this.petImage,
    required this.petStatus,
    this.donorName,
    this.donorEmail,
    this.adopter,
  });

  bool get isReturnToDonor => requestType == 'return_to_donor';
  bool get isPublicRehoming => requestType == 'public_rehoming';

  bool get isTerminal =>
      ['Completed', 'Published', 'Rejected', 'Cancelled', 'Donor Declined']
          .contains(status);

  bool get isActive => !isTerminal;

  bool get isHandoverPending => status == 'Handover Pending';
  bool get isMoreInfoRequired => status == 'Listing Information Required';
  bool get isDonorConfirmationPending => status == 'Donor Confirmation Pending';
  bool get isRehomingApprovalPending => status == 'Rehoming Approval Pending';
  bool get isApprovedForPublication => status == 'Approved for Publication';

  Color get statusColor {
    switch (status) {
      case 'Donor Confirmation Pending':
        return const Color(0xFFFF9B04); // amber
      case 'Rehoming Approval Pending':
        return const Color(0xFF1E88E5); // blue
      case 'Listing Information Required':
        return const Color(0xFFE65100); // deep orange
      case 'Approved for Publication':
        return const Color(0xFF43A047); // green
      case 'Handover Pending':
        return const Color(0xFF8E24AA); // purple
      case 'Completed':
      case 'Published':
        return const Color(0xFF2E7D32); // forest green
      case 'Donor Declined':
      case 'Rejected':
      case 'Cancelled':
        return const Color(0xFFC62828); // red
      default:
        return const Color(0xFF5D2E14);
    }
  }

  factory PetReturnRequest.fromJson(Map<String, dynamic> json) {
    int parseInt(dynamic val) {
      if (val is int) return val;
      if (val is String) return int.tryParse(val) ?? 0;
      return 0;
    }

    bool parseBool(dynamic val) {
      if (val is bool) return val;
      if (val is num) return val == 1;
      if (val is String) {
        final l = val.toLowerCase();
        return l == '1' || l == 'true' || l == 'yes';
      }
      return false;
    }

    List<TimelineEntry> timeline = [];
    if (json['status_timeline'] is List) {
      timeline = (json['status_timeline'] as List)
          .map((e) => TimelineEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    List<ReturnPhoto> photosList = [];
    if (json['photos'] is List) {
      photosList = (json['photos'] as List)
          .map((e) => ReturnPhoto.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    RehomingListingData? rehoming;
    if (json['rehoming_listing'] is Map) {
      rehoming = RehomingListingData.fromJson(
          Map<String, dynamic>.from(json['rehoming_listing']));
    }

    SafeAdopter? adopterObj;
    if (json['adopter'] is Map) {
      adopterObj =
          SafeAdopter.fromJson(Map<String, dynamic>.from(json['adopter']));
    }

    return PetReturnRequest(
      requestId: parseInt(json['request_id']),
      petId: parseInt(json['pet_id']),
      originalAdoptionId: json['original_adoption_id'] != null
          ? parseInt(json['original_adoption_id'])
          : null,
      currentAdopterId: parseInt(json['current_adopter_id']),
      originalDonorId: parseInt(json['original_donor_id']),
      requestType: (json['request_type'] ?? 'return_to_donor').toString(),
      reason: (json['reason'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      additionalInfo: json['additional_info']?.toString(),
      status: (json['status'] ?? 'Donor Confirmation Pending').toString(),
      donorResponse: json['donor_response']?.toString(),
      donorResponseNote: json['donor_response_note']?.toString(),
      adminNotes: json['admin_notes']?.toString(),
      adminHandoverConfirmation:
          parseBool(json['admin_handover_confirmation']),
      handoverConfirmedByAdopter:
          parseBool(json['handover_confirmed_by_adopter']),
      handoverConfirmedByReceiver:
          parseBool(json['handover_confirmed_by_receiver']),
      createdAt: (json['created_at'] ?? '').toString(),
      statusTimeline: timeline,
      photos: photosList,
      rehomingListing: rehoming,
      petName: (json['pet_name'] ?? 'Pet').toString(),
      species: (json['species'] ?? json['category'] ?? '').toString(),
      breed: (json['breed'] ?? 'Unknown Breed').toString(),
      age: (json['age'] ?? '').toString(),
      gender: (json['gender'] ?? '').toString(),
      petImage: (json['pet_image'] ?? json['image_url'] ?? '').toString(),
      petStatus: (json['pet_status'] ?? '').toString(),
      donorName: json['donor_name']?.toString(),
      donorEmail: json['donor_email']?.toString(),
      adopter: adopterObj,
    );
  }
}

class PreviouslyDonatedPetItem {
  final int petId;
  final String name;
  final String species;
  final String breed;
  final String age;
  final String gender;
  final String imageUrl;
  final String status;
  final bool isAdopted;
  final bool isRehoming;
  final int? previousPetId;
  final bool hasActiveReturn;
  final String createdAt;
  final List<Map<String, dynamic>> adoptions;
  final List<PetReturnRequest> returnRequests;
  final Map<String, dynamic>? rehomingPet;

  const PreviouslyDonatedPetItem({
    required this.petId,
    required this.name,
    required this.species,
    required this.breed,
    required this.age,
    required this.gender,
    required this.imageUrl,
    required this.status,
    required this.isAdopted,
    this.isRehoming = false,
    this.previousPetId,
    this.hasActiveReturn = false,
    required this.createdAt,
    this.adoptions = const [],
    this.returnRequests = const [],
    this.rehomingPet,
  });

  bool get hasActiveReturnRequest =>
      returnRequests.any((r) => r.isActive);

  PetReturnRequest? get activeReturnRequest {
    try {
      return returnRequests.firstWhere((r) => r.isActive);
    } catch (_) {
      return returnRequests.isNotEmpty ? returnRequests.first : null;
    }
  }

  bool get isRelistedRehoming =>
      isRehoming || rehomingPet != null || (previousPetId != null && previousPetId! > 0);

  factory PreviouslyDonatedPetItem.fromJson(Map<String, dynamic> json) {
    int parseInt(dynamic val) {
      if (val is int) return val;
      if (val is String) return int.tryParse(val) ?? 0;
      return 0;
    }

    bool parseBool(dynamic val) {
      if (val is bool) return val;
      if (val is num) return val == 1;
      if (val is String) {
        final l = val.toLowerCase();
        return l == '1' || l == 'true' || l == 'yes';
      }
      return false;
    }

    List<Map<String, dynamic>> adoptionsList = [];
    if (json['adoptions'] is List) {
      adoptionsList = (json['adoptions'] as List)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    List<PetReturnRequest> returnsList = [];
    if (json['return_requests'] is List) {
      returnsList = (json['return_requests'] as List)
          .map((e) => PetReturnRequest.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    Map<String, dynamic>? rehomingPetObj;
    if (json['rehoming_pet'] is Map) {
      rehomingPetObj = Map<String, dynamic>.from(json['rehoming_pet']);
    }

    return PreviouslyDonatedPetItem(
      petId: parseInt(json['pet_id']),
      name: (json['name'] ?? 'Pet').toString(),
      species: (json['species'] ?? json['category'] ?? '').toString(),
      breed: (json['breed'] ?? 'Unknown Breed').toString(),
      age: (json['age'] ?? '').toString(),
      gender: (json['gender'] ?? '').toString(),
      imageUrl: (json['image_url'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      isAdopted: parseBool(json['is_adopted']),
      isRehoming: parseBool(json['is_rehoming']),
      previousPetId: json['previous_pet_id'] != null
          ? parseInt(json['previous_pet_id'])
          : null,
      hasActiveReturn: parseBool(json['has_active_return']),
      createdAt: (json['created_at'] ?? '').toString(),
      adoptions: adoptionsList,
      returnRequests: returnsList,
      rehomingPet: rehomingPetObj,
    );
  }
}
