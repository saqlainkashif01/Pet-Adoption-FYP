import 'package:petadoption/models/request_models/application_model.dart';
import 'package:petadoption/models/response_models/payment.dart';
import 'package:petadoption/models/response_models/user_verification.dart';

class MeetupVerification {
  final String? meetupId;
  String? adopterVerificationStatus;
  final String? paymentStatus;
  final String? applicationId;
  final String? paymentId;
  final String? verificationId;
  final int? paymentAmount;
  final bool isFreeAdoption;
  final String? petName;
  final String? adopterName;
  final String? donorName;
  final String? adopterEmail;
  final String? donorEmail;
  final String? applicationStatus;
  final String? userVerificationStatus;
  String? adminVerificationStatus;
  final String? time;
  final String? createdAt;
  final String? proofPicUrl;
  final String? adopterIdFrontUrl;
  final String? adopterIdBackUrl;
  final String? securePhoneNumber;
  final String? secureCurrentAddress;
  final String? secureApproval;
  final bool donorConfirmed;
  final bool adopterConfirmed;
  final String? meetupLocation;
  final String? latitude;
  final String? longitude;

  UserVerification? userVerification;

  ApplicationModel? application;
  Payment? paymentInfo;

  int? displayMeetupNumber;
  int? displayApplicationNumber;
  String? userEmail;

  MeetupVerification({
    this.meetupId,
    this.adopterVerificationStatus,
    this.paymentStatus,
    this.applicationId,
    this.paymentId,
    this.verificationId,
    this.paymentAmount,
    this.isFreeAdoption = false,
    this.petName,
    this.adopterName,
    this.donorName,
    this.adopterEmail,
    this.donorEmail,
    this.applicationStatus,
    this.userVerificationStatus,
    this.adminVerificationStatus,
    this.time,
    this.createdAt,
    this.proofPicUrl,
    this.adopterIdFrontUrl,
    this.adopterIdBackUrl,
    this.securePhoneNumber,
    this.secureCurrentAddress,
    this.secureApproval,
    this.donorConfirmed = false,
    this.adopterConfirmed = false,
    this.meetupLocation,
    this.latitude,
    this.longitude,
    this.displayMeetupNumber,
    this.displayApplicationNumber,
    this.userEmail,
  });

  factory MeetupVerification.fromJson(Map<String, dynamic> json) {
    final parsedAmount = num.tryParse(
          (json['paymentAmount'] ?? json['payment_amount'])?.toString() ?? '',
        )?.toInt() ??
        0;
    final rawPaymentStatus =
        (json['paymentStatus'] ?? json['payment_status'])?.toString();
    final rawIsFree = json['isFreeAdoption'] ?? json['is_free_adoption'];
    final isFree = rawIsFree is bool
        ? rawIsFree
        : (rawIsFree?.toString().toLowerCase() == 'true' ||
            rawIsFree?.toString() == '1' ||
            parsedAmount <= 0 ||
            rawPaymentStatus?.toLowerCase() == 'waived');

    final adminStatus = (json['adminVerificationStatus'] ??
            json['admin_verification_status'] ??
            json['adopter_verification_status'])
        ?.toString();

    return MeetupVerification(
      meetupId: json['meetup_id']?.toString(),
      adopterVerificationStatus: adminStatus,
      paymentStatus: rawPaymentStatus,
      applicationId:
          (json['applicationId'] ?? json['application_id'])?.toString(),
      paymentId: json['payment_id']?.toString(),
      verificationId: json['verification_id']?.toString(),
      paymentAmount: parsedAmount,
      isFreeAdoption: isFree,
      petName: (json['petName'] ?? json['pet_name'])?.toString(),
      adopterName: (json['adopterName'] ?? json['adopter_name'])?.toString(),
      donorName: (json['donorName'] ?? json['donor_name'])?.toString(),
      adopterEmail: (json['adopterEmail'] ?? json['adopter_email'])?.toString(),
      donorEmail: (json['donorEmail'] ?? json['donor_email'])?.toString(),
      applicationStatus:
          (json['applicationStatus'] ?? json['application_status'])?.toString(),
      userVerificationStatus:
          (json['userVerificationStatus'] ?? json['user_verification_status'])
              ?.toString(),
      adminVerificationStatus: adminStatus,
      time: json['time']?.toString(),
      createdAt: json['created_at']?.toString(),
      proofPicUrl: (json['secure_meetup_proof_pic_url'] ?? json['proof_pic_url'])?.toString(),
      adopterIdFrontUrl: (json['secure_adopter_id_front_url'] ?? json['adopter_id_front_url'])?.toString(),
      adopterIdBackUrl: (json['secure_adopter_id_back_url'] ?? json['adopter_id_back_url'])?.toString(),
      securePhoneNumber: json['secure_phone_number']?.toString(),
      secureCurrentAddress: json['secure_current_address']?.toString(),
      secureApproval: json['secure_meetup_approval']?.toString(),
      donorConfirmed: json['donor_confirmed'] == true ||
          json['donor_confirmed'] == 1 ||
          json['donor_confirmed']?.toString() == '1',
      adopterConfirmed: json['adopter_confirmed'] == true ||
          json['adopter_confirmed'] == 1 ||
          json['adopter_confirmed']?.toString() == '1',
      meetupLocation:
          (json['secure_current_address'] ?? json['location'])?.toString(),
      latitude: (json['secure_latitude'] ??
              json['meetup_latitude'] ??
              json['latitude'])
          ?.toString(),
      longitude: (json['secure_longitude'] ??
              json['meetup_longitude'] ??
              json['longitude'])
          ?.toString(),
      userEmail:
          (json['adopter_email'] ?? json['user_email'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {};
    if (meetupId != null) data['meetup_id'] = meetupId;
    if (adopterVerificationStatus != null) {
      data['adopter_verification_status'] = adopterVerificationStatus;
    }
    if (adminVerificationStatus != null) {
      data['admin_verification_status'] = adminVerificationStatus;
    }
    if (paymentStatus != null) data['payment_status'] = paymentStatus;
    if (applicationId != null) data['application_id'] = applicationId;
    if (paymentId != null) data['payment_id'] = paymentId;
    if (verificationId != null) data['verification_id'] = verificationId;
    if (paymentAmount != null) data['payment_amount'] = paymentAmount;
    if (time != null) data['time'] = time;
    if (createdAt != null) data['created_at'] = createdAt;
    return data;
  }
}
