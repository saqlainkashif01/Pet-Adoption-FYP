import 'package:intl/intl.dart';

class MyAdoptionItem {
  final int id;
  final int petId;
  final String name;
  final String species;
  final String breed;
  final String age;
  final String gender;
  final String imageUrl;
  final String locationLabel;
  final String description;
  final int? meetupId;
  final int? adoptionId;
  final String status;
  final String? handoverDate;
  final String? meetupTime;
  final String? meetupLocation;
  final bool postAdoptionCheckinPending;
  final int? pendingCheckupId;
  final String? pendingMilestone;
  final String? pendingDueDate;

  const MyAdoptionItem({
    required this.id,
    required this.petId,
    required this.name,
    required this.species,
    required this.breed,
    required this.age,
    required this.gender,
    required this.imageUrl,
    required this.locationLabel,
    this.description = '',
    this.meetupId,
    this.adoptionId,
    required this.status,
    this.handoverDate,
    this.meetupTime,
    this.meetupLocation,
    this.postAdoptionCheckinPending = false,
    this.pendingCheckupId,
    this.pendingMilestone,
    this.pendingDueDate,
  });

  factory MyAdoptionItem.fromJson(Map<String, dynamic> json) {
    int parseInt(dynamic val) {
      if (val is int) return val;
      if (val is String) return int.tryParse(val) ?? 0;
      return 0;
    }

    int? parseNullableInt(dynamic val) {
      if (val == null) return null;
      if (val is int) return val;
      if (val is String) return int.tryParse(val);
      return null;
    }

    bool parseBool(dynamic val) {
      if (val is bool) return val;
      if (val is num) return val == 1;
      if (val is String) {
        final lower = val.toLowerCase();
        return lower == 'true' || lower == '1' || lower == 'yes';
      }
      return false;
    }

    final petData =
        json['pet'] is Map ? Map<String, dynamic>.from(json['pet']) : json;

    return MyAdoptionItem(
      id: parseInt(
          json['id'] ?? petData['id'] ?? json['pet_id'] ?? petData['pet_id']),
      petId: parseInt(
          json['pet_id'] ?? petData['pet_id'] ?? json['id'] ?? petData['id']),
      name: (json['name'] ?? petData['name'] ?? 'Pet').toString(),
      species: (json['species'] ??
              petData['species'] ??
              json['category'] ??
              petData['category'] ??
              'Pet')
          .toString(),
      breed: (json['breed'] ?? petData['breed'] ?? 'Unknown Breed').toString(),
      age: (json['age'] ?? petData['age'] ?? '').toString(),
      gender: (json['gender'] ?? petData['gender'] ?? '').toString(),
      imageUrl: (json['image_url'] ?? petData['image_url'] ?? '').toString(),
      locationLabel: (json['location_label'] ??
              petData['location_label'] ??
              json['meetup_location'] ??
              '')
          .toString(),
      description:
          (json['description'] ?? petData['description'] ?? '').toString(),
      meetupId: parseNullableInt(json['meetup_id'] ?? json['adoption_id']),
      adoptionId: parseNullableInt(json['adoption_id'] ?? json['meetup_id']),
      status: (json['status'] ?? json['adoption_status'] ?? 'Pending Request')
          .toString(),
      handoverDate: (json['handover_date'] ?? json['meetup_time'])?.toString(),
      meetupTime: (json['meetup_time'] ?? json['handover_date'])?.toString(),
      meetupLocation:
          (json['meetup_location'] ?? json['location_label'])?.toString(),
      postAdoptionCheckinPending: parseBool(
          json['post_adoption_checkin_pending'] ??
              json['has_pending_checkin'] ??
              json['is_checkin_pending']),
      pendingCheckupId: parseNullableInt(json['pending_checkup_id']),
      pendingMilestone: json['pending_milestone']?.toString(),
      pendingDueDate: json['pending_due_date']?.toString(),
    );
  }

  bool get isCompleted =>
      status.toLowerCase().contains('completed') ||
      status.toLowerCase().contains('adopted');

  bool get isApprovedMeetup =>
      status.toLowerCase().contains('approved') ||
      status.toLowerCase().contains('scheduled');

  bool get isRejected =>
      status.toLowerCase().contains('reject') ||
      status.toLowerCase().contains('cancel');

  bool get isPending => !isCompleted && !isApprovedMeetup && !isRejected;

  String get statusPillLabel {
    if (isCompleted) return 'Adopted';
    if (isApprovedMeetup) return 'Meetup Scheduled';
    if (isRejected) return 'Rejected';
    return 'Pending';
  }

  String? get formattedHandoverDate {
    final raw = handoverDate ?? meetupTime;
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final dt = DateTime.parse(raw).toLocal();
      return DateFormat('MMM d, yyyy • h:mm a').format(dt);
    } catch (_) {
      return raw;
    }
  }
}
