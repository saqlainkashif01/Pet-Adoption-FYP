import 'package:petadoption/models/request_models/application_model.dart';
import 'package:petadoption/models/response_models/meetup_verification.dart';
import 'package:petadoption/models/response_models/payment.dart';
import 'package:petadoption/models/response_models/user_verification.dart';

class Meetup {
  String? userId;

  String? location;
  String? latitude;
  String? longitude;
  String? receiverId;
  String? meetupId;
  String? petId;
  String? donorId;
  String? adopterId;
  String? time;
  bool? isAcceptedByDonor;
  bool? isAcceptedByAdopter;
  String? createdAt;
  String? adopterName;
  String? donorName;
  String? petName;
  String? addVerification;
  String? rejectionReason;
  String? adopterEmail; // new
  String? donorEmail; // new
  String? paymentStatus;
  int? paymentAmount;
  String? adopterVerificationStatus;
  String? paymentRequestStatus;
  String? status;
  String? petStatus;
  String? petImage;
  String? venueType;
  String? notes;
  String? rescheduleNote;
  String? proposedTime;
  String? adopterRole;
  String? adopterTrustStatus;
  bool? petIsAdopted;
  bool? petIsFree;
  int? petAdoptionFeePkr;
  MeetupVerification? verificationmeetup;
  UserVerification? userVerification;

  ApplicationModel? application;
  Payment? paymentInfo;

  String? get locationName => location;
  String? get address => location;
  bool get isPaymentConfirmed {
    if (isFreeAdoption) return true;
    final pStatus = (verificationmeetup?.paymentStatus ?? paymentStatus ?? '')
        .toLowerCase()
        .trim();
    return pStatus == 'approved' ||
        pStatus == 'paid' ||
        pStatus == 'completed' ||
        pStatus == 'verified';
  }

  bool get isCompleted {
    if (!isFreeAdoption && !isPaymentConfirmed) return false;
    return (status ?? '').toLowerCase() == 'completed' ||
        (petStatus ?? '').toLowerCase() == 'adopted' ||
        petIsAdopted == true;
  }
  bool get isFreeAdoption {
    if (petIsFree != null || petAdoptionFeePkr != null) {
      return petIsFree == true || (petAdoptionFeePkr ?? 0) <= 0;
    }
    final pStatus =
        (verificationmeetup?.paymentStatus ?? paymentStatus ?? '').toLowerCase();
    return pStatus == 'waived';
  }

  Meetup({
    this.userId,
    this.meetupId,
    this.petId,
    this.donorId,
    this.adopterId,
    this.location,
    this.latitude,
    this.longitude,
    this.time,
    this.isAcceptedByDonor,
    this.isAcceptedByAdopter,
    this.createdAt,
    this.adopterName,
    this.donorName,
    this.petName,
    this.addVerification,
    this.rejectionReason,
    this.receiverId,
    this.adopterEmail, // new
    this.donorEmail, // new
    this.paymentStatus,
    this.paymentAmount,
    this.adopterVerificationStatus,
    this.paymentRequestStatus,
    this.status,
    this.petStatus,
    this.petImage,
    this.venueType,
    this.notes,
    this.rescheduleNote,
    this.proposedTime,
    this.adopterRole,
    this.adopterTrustStatus,
    this.petIsAdopted,
    this.petIsFree,
    this.petAdoptionFeePkr,
  });

  factory Meetup.fromJson(Map<String, dynamic> json) {
    final m = Meetup(
      userId: json['user_id']?.toString(),
      meetupId: json['meetup_id']?.toString(),
      petId: json['pet_id']?.toString(),
      donorId: json['donor_id']?.toString(),
      adopterId: json['adopter_id']?.toString(),
      location: (json['location'] ?? json['location_name'] ?? json['address'])
          as String?,
      latitude: json['latitude']?.toString(),
      longitude: json['longitude']?.toString(),
      time: json['time'] as String?,
      isAcceptedByDonor: json['is_accepted_by_donor'] is bool
          ? json['is_accepted_by_donor'] as bool
          : (json['is_accepted_by_donor'] != null
              ? [1, '1', 'true', true].contains(json['is_accepted_by_donor'])
              : null),
      isAcceptedByAdopter: json['is_accepted_by_adopter'] is bool
          ? json['is_accepted_by_adopter'] as bool
          : (json['is_accepted_by_adopter'] != null
              ? [1, '1', 'true', true].contains(json['is_accepted_by_adopter'])
              : null),
      createdAt: json['created_at'] as String?,
      adopterName: json['adopter_name'] as String?,
      donorName: json['donor_name'] as String?,
      petName: json['pet_name'] as String?,
      addVerification: json['add_verification'] as String?,
      rejectionReason: json['rejection_reason'] as String?,
      receiverId: json['receiver_id']?.toString(),
      adopterEmail: json['adopter_email'] as String?, // new
      donorEmail: json['donor_email'] as String?, // new
      paymentStatus: json['payment_status']?.toString(),
      paymentAmount: num.tryParse(json['payment_amount']?.toString() ?? '')?.toInt(),
      adopterVerificationStatus: (json['adopter_verification_status'] ??
              json['adopter_user_verification_status'])
          ?.toString(),
      paymentRequestStatus: json['payment_request_status']?.toString(),
      status: json['status']?.toString(),
      petStatus: (json['pet_status'] ?? json['petStatus'])?.toString(),
      petImage: json['pet_image']?.toString(),
      venueType: json['venue_type']?.toString(),
      notes: json['notes']?.toString(),
      rescheduleNote: json['reschedule_note']?.toString(),
      proposedTime: json['proposed_time']?.toString(),
      adopterRole: json['adopter_role']?.toString(),
      adopterTrustStatus: json['adopter_trust_status']?.toString(),
      petIsAdopted: json['pet_is_adopted'] == true ||
          json['pet_is_adopted'] == 1 ||
          json['pet_is_adopted']?.toString() == '1' ||
          json['pet_is_adopted']?.toString().toLowerCase() == 'true',
      petIsFree: json['pet_is_free'] == null
          ? null
          : (json['pet_is_free'] == true ||
              json['pet_is_free'] == 1 ||
              json['pet_is_free']?.toString() == '1' ||
              json['pet_is_free']?.toString().toLowerCase() == 'true'),
      petAdoptionFeePkr:
          num.tryParse(json['pet_adoption_fee_pkr']?.toString() ?? '')?.toInt(),
    );

    if (json['payment_status'] != null ||
        json['adopter_verification_status'] != null ||
        json['verification_id'] != null ||
        json['payment_id'] != null ||
        json['application_id'] != null ||
        json['payment_amount'] != null) {
      m.verificationmeetup = MeetupVerification(
        meetupId: json['meetup_id']?.toString(),
        adopterVerificationStatus:
            json['adopter_verification_status']?.toString(),
        paymentStatus: json['payment_status']?.toString(),
        paymentAmount:
            num.tryParse(json['payment_amount']?.toString() ?? '')?.toInt(),
        paymentId: json['payment_id']?.toString(),
        applicationId: json['application_id']?.toString(),
        verificationId: json['verification_id']?.toString(),
      );
    }

    if (json['payment_id'] != null ||
        (json['payment_amount'] != null &&
            num.tryParse(json['payment_amount'].toString()) != null &&
            num.parse(json['payment_amount'].toString()) > 0)) {
      m.paymentInfo = Payment(
        paymentId: json['payment_id']?.toString() ?? '1',
        amount: num.tryParse(json['payment_amount']?.toString() ?? '')?.toInt() ??
            0,
        userId: json['adopter_id']?.toString(),
        meetupId: json['meetup_id']?.toString(),
      );
    }

    if (json['adopter_user_verification_status'] != null ||
        json['adopter_verification_status'] != null) {
      m.userVerification = UserVerification(
        verificationStatus: (json['adopter_verification_status'] ??
                json['adopter_user_verification_status'])
            ?.toString(),
        userId: json['adopter_id']?.toString(),
      );
    }

    return m;
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {};
    if (userId != null) data['user_id'] = userId;
    if (meetupId != null) data['meetup_id'] = meetupId;
    if (petId != null) data['pet_id'] = petId;
    if (donorId != null) data['donor_id'] = donorId;
    if (adopterId != null) data['adopter_id'] = adopterId;
    if (location != null) data['location'] = location;
    if (latitude != null) data['latitude'] = latitude;
    if (longitude != null) data['longitude'] = longitude;
    if (time != null) data['time'] = time;
    if (isAcceptedByDonor != null) {
      data['is_accepted_by_donor'] = isAcceptedByDonor;
    }
    if (isAcceptedByAdopter != null) {
      data['is_accepted_by_adopter'] = isAcceptedByAdopter;
    }
    if (createdAt != null) data['created_at'] = createdAt;
    if (adopterName != null) data['adopter_name'] = adopterName;
    if (donorName != null) data['donor_name'] = donorName;
    if (petName != null) data['pet_name'] = petName;
    if (addVerification != null) data['add_verification'] = addVerification;
    if (rejectionReason != null) data['rejection_reason'] = rejectionReason;
    if (receiverId != null) data['receiver_id'] = receiverId;
    if (adopterEmail != null) data['adopter_email'] = adopterEmail; // new
    if (donorEmail != null) data['donor_email'] = donorEmail; // new
    if (paymentStatus != null) data['payment_status'] = paymentStatus;
    if (paymentAmount != null) data['payment_amount'] = paymentAmount;
    if (adopterVerificationStatus != null) {
      data['adopter_verification_status'] = adopterVerificationStatus;
    }
    if (paymentRequestStatus != null) {
      data['payment_request_status'] = paymentRequestStatus;
    }
    if (venueType != null) data['venue_type'] = venueType;
    if (notes != null) data['notes'] = notes;
    if (rescheduleNote != null) data['reschedule_note'] = rescheduleNote;
    if (proposedTime != null) data['proposed_time'] = proposedTime;
    return data;
  }
}
