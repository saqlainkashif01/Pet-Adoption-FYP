import 'package:flutter/material.dart';

class StrayReport {
  final int id;
  final String reporterEmail;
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
  final String? claimedByEmail;
  final String? claimedByName;
  final String? rescueProofUrl;
  final int? convertedPetId;
  final DateTime? createdAt;
  final double? distanceKm;

  StrayReport({
    required this.id,
    required this.reporterEmail,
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
    this.claimedByEmail,
    this.claimedByName,
    this.rescueProofUrl,
    this.convertedPetId,
    this.createdAt,
    this.distanceKm,
  });

  factory StrayReport.fromJson(Map<String, dynamic> json) {
    return StrayReport(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      reporterEmail: json['reporter_email']?.toString() ?? '',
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
      claimedByEmail: json['claimed_by_email']?.toString(),
      claimedByName: json['claimed_by_name']?.toString(),
      rescueProofUrl: json['rescue_proof_url']?.toString(),
      convertedPetId: json['converted_pet_id'] is int ? json['converted_pet_id'] as int : int.tryParse(json['converted_pet_id']?.toString() ?? ''),
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      distanceKm: json['distance_km'] is num ? (json['distance_km'] as num).toDouble() : double.tryParse(json['distance_km']?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'reporter_email': reporterEmail,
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
      if (claimedByEmail != null) 'claimed_by_email': claimedByEmail,
      if (claimedByName != null) 'claimed_by_name': claimedByName,
      if (rescueProofUrl != null) 'rescue_proof_url': rescueProofUrl,
      if (convertedPetId != null) 'converted_pet_id': convertedPetId,
      if (createdAt != null) 'created_at': createdAt?.toIso8601String(),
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

  Color get severityColor {
    if (isCritical) return const Color(0xFFD32F2F);
    if (isInjured) return const Color(0xFFF57C00);
    return const Color(0xFFE65100);
  }

  Color get statusColor {
    if (isRescued || isListedForAdoption) return const Color(0xFF2E7D32);
    if (isClaimed) return const Color(0xFF1976D2);
    if (isDismissed) return Colors.grey;
    return severityColor;
  }
}
