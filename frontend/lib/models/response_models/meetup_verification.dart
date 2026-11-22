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
  final String? time;
  final String? createdAt;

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
    this.time,
    this.createdAt,
    this.displayMeetupNumber,
    this.displayApplicationNumber,
    this.userEmail,
  });

  factory MeetupVerification.fromJson(Map<String, dynamic> json) {
    return MeetupVerification(
      meetupId: json['meetup_id']?.toString(),
      adopterVerificationStatus: json['adopter_verification_status']?.toString(),
      paymentStatus: json['payment_status']?.toString(),
      applicationId: json['application_id']?.toString(),
      paymentId: json['payment_id']?.toString(),
      verificationId: json['verification_id']?.toString(),
      paymentAmount: num.tryParse(json['payment_amount']?.toString() ?? '')?.toInt(),
      time: json['time']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {};
    if (meetupId != null) data['meetup_id'] = meetupId;
    if (adopterVerificationStatus != null) {
      data['adopter_verification_status'] = adopterVerificationStatus;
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
