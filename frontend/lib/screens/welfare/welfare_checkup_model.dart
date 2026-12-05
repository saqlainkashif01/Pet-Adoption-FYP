import 'package:flutter/material.dart';

class WelfareCheckup {
  final int id;
  final int adoptionId;
  final int petId;
  final int adopterId;
  final String milestoneLabel;
  final DateTime dueDate;
  final String? photoUrl;
  final double? similarityScore;
  final String aiVerificationStatus;
  final String? healthStatus;
  final String? adopterNotes;
  final String riskScore;
  final String status;
  final DateTime? submittedAt;
  final String? petName;
  final String? petBreed;
  final String? petCategory;
  final String? baselinePhotoUrl;
  final String? adopterName;
  final String? adopterEmail;
  final String? adopterPhone;
  final String? donorName;
  final String? donorEmail;
  final int overdueDays;
  final bool isSevenDaysOverdue;
  final String adopterTrustStatus;
  final bool adopterIsAdoptionRestricted;
  final String? trustFlagReason;
  final String? trustTier;
  final int completedAdoptionsCount;
  final int onTimeCheckinsCount;
  final int maxOverdueDays;

  WelfareCheckup({
    required this.id,
    required this.adoptionId,
    required this.petId,
    required this.adopterId,
    required this.milestoneLabel,
    required this.dueDate,
    this.photoUrl,
    this.similarityScore,
    this.aiVerificationStatus = 'Pending',
    this.healthStatus,
    this.adopterNotes,
    this.riskScore = 'Low',
    this.status = 'Pending',
    this.submittedAt,
    this.petName,
    this.petBreed,
    this.petCategory,
    this.baselinePhotoUrl,
    this.adopterName,
    this.adopterEmail,
    this.adopterPhone,
    this.donorName,
    this.donorEmail,
    this.overdueDays = 0,
    this.isSevenDaysOverdue = false,
    this.adopterTrustStatus = 'trusted',
    this.adopterIsAdoptionRestricted = false,
    this.trustFlagReason,
    this.trustTier,
    this.completedAdoptionsCount = 0,
    this.onTimeCheckinsCount = 0,
    this.maxOverdueDays = 0,
  });

  static bool _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final str = value?.toString().trim().toLowerCase();
    return str == 'true' || str == '1';
  }

  factory WelfareCheckup.fromJson(Map<String, dynamic> json) {
    DateTime parsedDueDate = DateTime.now();
    if (json['due_date'] != null) {
      parsedDueDate = DateTime.tryParse(json['due_date'].toString()) ?? DateTime.now();
    }

    DateTime? parsedSubmittedAt;
    if (json['submitted_at'] != null) {
      parsedSubmittedAt = DateTime.tryParse(json['submitted_at'].toString());
    }

    double? parsedSim;
    if (json['similarity_score'] != null) {
      parsedSim = double.tryParse(json['similarity_score'].toString());
    }

    return WelfareCheckup(
      id: int.tryParse(json['id'].toString()) ?? 0,
      adoptionId: int.tryParse(json['adoption_id'].toString()) ?? 0,
      petId: int.tryParse(json['pet_id'].toString()) ?? 0,
      adopterId: int.tryParse(json['adopter_id'].toString()) ?? 0,
      milestoneLabel: json['milestone_label']?.toString() ?? 'Check-In',
      dueDate: parsedDueDate,
      photoUrl: json['photo_url']?.toString(),
      similarityScore: parsedSim,
      aiVerificationStatus: json['ai_verification_status']?.toString() ?? 'Pending',
      healthStatus: json['health_status']?.toString(),
      adopterNotes: json['adopter_notes']?.toString(),
      riskScore: json['risk_score']?.toString() ?? 'Low',
      status: json['status']?.toString() ?? 'Pending',
      submittedAt: parsedSubmittedAt,
      petName: json['pet_name']?.toString(),
      petBreed: json['pet_breed']?.toString(),
      petCategory: json['pet_category']?.toString(),
      baselinePhotoUrl: json['baseline_photo_url']?.toString(),
      adopterName: json['adopter_name']?.toString(),
      adopterEmail: json['adopter_email']?.toString(),
      adopterPhone: json['adopter_phone']?.toString(),
      donorName: json['donor_name']?.toString(),
      donorEmail: json['donor_email']?.toString(),
      overdueDays: int.tryParse(json['overdue_days']?.toString() ?? '0') ?? 0,
      isSevenDaysOverdue: _parseBool(json['is_seven_days_overdue']),
      adopterTrustStatus: json['trust_status']?.toString() ?? 'trusted',
      adopterIsAdoptionRestricted: _parseBool(json['is_adoption_restricted']),
      trustFlagReason: json['trust_flag_reason']?.toString(),
      trustTier: json['trust_tier']?.toString(),
      completedAdoptionsCount: int.tryParse(json['completed_adoptions_count']?.toString() ?? '0') ?? 0,
      onTimeCheckinsCount: int.tryParse(json['on_time_checkins_count']?.toString() ?? '0') ?? 0,
      maxOverdueDays: int.tryParse(json['max_overdue_days']?.toString() ?? '0') ?? 0,
    );
  }

  bool get isSubmitted => status.toLowerCase() == 'submitted';
  bool get isVerified => status.toLowerCase() == 'verified';
  bool get isFlagged => status.toLowerCase() == 'flagged';
  bool get isPending => status.toLowerCase() == 'pending';
  bool get isIncomplete => !isSubmitted && !isVerified;
  bool get isAdopterLessTrusted =>
      adopterIsAdoptionRestricted ||
      adopterTrustStatus.trim().toLowerCase() == 'less_trusted' ||
      trustTier == 'less_trusted_7d' ||
      trustTier == 'restricted_30d';
  int get effectiveOverdueDays =>
      overdueDays > 0 ? overdueDays : (isIncomplete ? daysOverdue : 0);
  bool get isSevenPlusDaysOverdue =>
      isIncomplete && (isSevenDaysOverdue || effectiveOverdueDays >= 7);
  bool get isThirtyPlusDaysOverdue =>
      isIncomplete && effectiveOverdueDays >= 30;

  bool get isOverdue {
    if (isSubmitted || isVerified) {
      if (submittedAt == null) return false;
      return submittedAt!.isAfter(dueDate.add(const Duration(days: 1)));
    }
    return DateTime.now().isAfter(dueDate.add(const Duration(days: 1)));
  }

  int get daysOverdue {
    final ref = (isSubmitted || isVerified) && submittedAt != null ? submittedAt! : DateTime.now();
    final diff = ref.difference(dueDate).inDays;
    return diff > 0 ? diff : 0;
  }

  String get matchPercentage {
    if (similarityScore == null) return 'N/A';
    return '${(similarityScore! * 100).toStringAsFixed(1)}%';
  }

  Color get riskColor {
    switch (riskScore.toLowerCase()) {
      case 'high':
        return const Color(0xFFD32F2F);
      case 'medium':
        return const Color(0xFFF57C00);
      case 'low':
      default:
        return const Color(0xFF388E3C);
    }
  }

  Color get statusColor {
    switch (status.toLowerCase()) {
      case 'verified':
        return const Color(0xFF2E7D32);
      case 'flagged':
        return const Color(0xFFC62828);
      case 'submitted':
        return const Color(0xFF1565C0);
      case 'pending':
      default:
        return const Color(0xFFE65100);
    }
  }

  Color get aiVerificationColor {
    if (aiVerificationStatus == 'Verified Match') {
      return const Color(0xFF2E7D32);
    } else if (aiVerificationStatus == 'Manual Review Required') {
      return const Color(0xFFC62828);
    }
    return const Color(0xFF757575);
  }
}
