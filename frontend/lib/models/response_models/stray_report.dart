import 'package:flutter/material.dart';
import 'package:petadoption/models/response_models/pet_response.dart';

class StrayReport {
  final int id;
  final int? reporterId;
  final String reporterEmail;
  final String? reporterName;
  final String species;
  final String? detectedBreed;
  final String conditionSeverity;
  final String? description;
  final String? photoUrl;
  final double latitude;
  final double longitude;
  final String? locationLabel;
  final int reportCount;
  final String status;
  final String? claimedBy;
  final String? claimedByEmail;
  final String? claimedByName;
  final DateTime? claimedAt;
  final String? rescueProofUrl;
  final int? convertedPetId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final double? distanceKm;

  StrayReport({
    required this.id,
    this.reporterId,
    required this.reporterEmail,
    this.reporterName,
    required this.species,
    this.detectedBreed,
    this.conditionSeverity = 'Injured',
    this.description,
    this.photoUrl,
    required this.latitude,
    required this.longitude,
    this.locationLabel,
    this.reportCount = 1,
    this.status = 'Reported',
    this.claimedBy,
    this.claimedByEmail,
    this.claimedByName,
    this.claimedAt,
    this.rescueProofUrl,
    this.convertedPetId,
    this.createdAt,
    this.updatedAt,
    this.distanceKm,
  });

  factory StrayReport.fromJson(Map<String, dynamic> json) {
    final ngoName = json['claimed_by_ngo_name']?.toString().trim();
    final rawClaimedName = json['claimed_by_name']?.toString().trim();
    final resolvedClaimedName = (ngoName != null && ngoName.isNotEmpty)
        ? ngoName
        : (rawClaimedName != null && rawClaimedName.isNotEmpty ? rawClaimedName : null);

    return StrayReport(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      reporterId: _parseOptionalInt(json['reporter_id']),
      reporterEmail: json['reporter_email']?.toString() ?? '',
      reporterName: json['reporter_name']?.toString(),
      species: json['species']?.toString() ?? 'Dog',
      detectedBreed: json['detected_breed']?.toString(),
      conditionSeverity: json['condition_severity']?.toString() ?? 'Injured',
      description: json['description']?.toString(),
      photoUrl: json['photo_url']?.toString(),
      latitude: json['latitude'] is num ? (json['latitude'] as num).toDouble() : double.tryParse(json['latitude']?.toString() ?? '0.0') ?? 0.0,
      longitude: json['longitude'] is num ? (json['longitude'] as num).toDouble() : double.tryParse(json['longitude']?.toString() ?? '0.0') ?? 0.0,
      locationLabel: json['location_label']?.toString(),
      reportCount: json['report_count'] is int ? json['report_count'] as int : int.tryParse(json['report_count']?.toString() ?? '1') ?? 1,
      status: json['status']?.toString() ?? 'Reported',
      claimedBy: json['claimed_by']?.toString(),
      claimedByEmail: json['claimed_by_email']?.toString(),
      claimedByName: resolvedClaimedName,
      claimedAt: json['claimed_at'] != null ? DateTime.tryParse(json['claimed_at'].toString()) : null,
      rescueProofUrl: _resolveNonEmptyString(json['rescue_photo_url']) ??
          _resolveNonEmptyString(json['rescue_proof_url']),
      convertedPetId: _parseOptionalInt(
          json['converted_pet_id'] ?? json['listed_pet_id'] ?? json['pet_id']),
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      updatedAt: json['updated_at'] != null ? DateTime.tryParse(json['updated_at'].toString()) : null,
      distanceKm: json['distance_km'] is num ? (json['distance_km'] as num).toDouble() : double.tryParse(json['distance_km']?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (reporterId != null) 'reporter_id': reporterId,
      'reporter_email': reporterEmail,
      if (reporterName != null) 'reporter_name': reporterName,
      'species': species,
      if (detectedBreed != null) 'detected_breed': detectedBreed,
      'condition_severity': conditionSeverity,
      if (description != null) 'description': description,
      if (photoUrl != null) 'photo_url': photoUrl,
      'latitude': latitude,
      'longitude': longitude,
      if (locationLabel != null) 'location_label': locationLabel,
      'report_count': reportCount,
      'status': status,
      if (claimedBy != null) 'claimed_by': claimedBy,
      if (claimedByEmail != null) 'claimed_by_email': claimedByEmail,
      if (claimedByName != null) 'claimed_by_name': claimedByName,
      if (claimedAt != null) 'claimed_at': claimedAt?.toIso8601String(),
      if (rescueProofUrl != null) 'rescue_proof_url': rescueProofUrl,
      if (convertedPetId != null) 'converted_pet_id': convertedPetId,
      if (createdAt != null) 'created_at': createdAt?.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt?.toIso8601String(),
      if (distanceKm != null) 'distance_km': distanceKm,
    };
  }

  bool get isCritical => conditionSeverity.toLowerCase() == 'critical';
  bool get isInjured => conditionSeverity.toLowerCase() == 'injured';
  bool get isNeedsShelter => conditionSeverity.toLowerCase() == 'needs shelter';

  bool get isReported => status.toLowerCase() == 'reported';
  bool get isClaimed => status.toLowerCase() == 'claimed';
  bool get isRescued => status.toLowerCase() == 'rescued';
  bool get isListedForAdoption => status.toLowerCase() == 'listedforadoption';
  bool get isDismissed => status.toLowerCase() == 'dismissed';
  bool get hasRescuePhoto => rescueProofUrl != null && rescueProofUrl!.trim().isNotEmpty;

  static String? _resolveNonEmptyString(dynamic value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) return null;
    return text;
  }

  Color get severityColor {
    if (isCritical) return const Color(0xFFD32F2F);
    if (isInjured) return const Color(0xFFF57C00);
    return const Color(0xFFE65100);
  }

  static int? _parseOptionalInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  PetResponse toPetResponse() {
    final cleanBreed = detectedBreed?.trim();
    final hasBreed = cleanBreed != null && cleanBreed.isNotEmpty;
    final cleanProof = rescueProofUrl?.trim();
    final cleanPhoto = photoUrl?.trim();
    final resolvedImage = (cleanProof != null && cleanProof.isNotEmpty)
        ? cleanProof
        : (cleanPhoto != null && cleanPhoto.isNotEmpty ? cleanPhoto : null);
    final cleanClaimedName = claimedByName?.trim();
    final hasShelter = cleanClaimedName != null && cleanClaimedName.isNotEmpty;
    final cleanDesc = description?.trim();

    return PetResponse(
      petId: convertedPetId?.toString(),
      name: hasBreed
          ? '$species • $cleanBreed'
          : (isRescued || isListedForAdoption
              ? 'Rescued $species'
              : '$species #$id'),
      animal: species,
      breed: hasBreed ? cleanBreed : null,
      description: (cleanDesc != null && cleanDesc.isNotEmpty)
          ? cleanDesc
          : 'Reported stray $species (Condition: $conditionSeverity).',
      image: resolvedImage,
      location: locationLabel,
      locationLabel: locationLabel,
      latitude: latitude,
      longitude: longitude,
      distanceKm: distanceKm,
      status: isListedForAdoption ? 'available' : status,
      ownerName: hasShelter
          ? cleanClaimedName
          : (reporterEmail.trim().isNotEmpty
              ? reporterEmail
              : 'Community Reporter'),
      userEmail: (claimedByEmail != null && claimedByEmail!.trim().isNotEmpty)
          ? claimedByEmail
          : reporterEmail,
      isShelterListing: hasShelter,
      shelterName: hasShelter ? cleanClaimedName : null,
    );
  }

  Color get statusColor {
    if (isRescued || isListedForAdoption) return const Color(0xFF2E7D32);
    if (isClaimed) return const Color(0xFF1976D2);
    if (isDismissed) return Colors.grey;
    return severityColor;
  }
}
