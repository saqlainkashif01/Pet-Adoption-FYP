// secure_meetup.dart

import 'package:petadoption/models/response_models/meetup.dart';

class SecureMeetup {
  String? secureMeetupId;
  String? meetupId;
  String? proofPicUrl;
  String? adopterIdFrontUrl;
  String? adopterIdBackUrl;
  String? phoneNumber;
  String? currentAddress;
  String? location;
  String? locationName;
  String? address;
  String? latitude;
  String? longitude;
  String? time;
  String? submittedBy;
  String? approval;
  String? rejectionReason;
  bool donorConfirmed;
  bool adopterConfirmed;

  Meetup? meetupinfo;

  SecureMeetup(
      {this.secureMeetupId,
      this.meetupId,
      this.proofPicUrl,
      this.adopterIdFrontUrl,
      this.adopterIdBackUrl,
      this.phoneNumber,
      this.currentAddress,
      this.location,
      this.locationName,
      this.address,
      this.latitude,
      this.longitude,
      this.time,
      this.submittedBy,
      this.approval,
      this.rejectionReason,
      this.donorConfirmed = false,
      this.adopterConfirmed = false});

  factory SecureMeetup.fromJson(Map<String, dynamic> json) {
    return SecureMeetup(
      secureMeetupId: json['secure_meetup_id']?.toString(),
      meetupId: json['meetup_id']?.toString(),
      proofPicUrl: json['proof_pic_url']?.toString(),
      adopterIdFrontUrl: json['adopter_id_front_url']?.toString(),
      adopterIdBackUrl: json['adopter_id_back_url']?.toString(),
      phoneNumber: json['phone_number']?.toString(),
      currentAddress: json['current_address']?.toString(),
      location: (json['location'] ?? json['location_name'] ?? json['address'])?.toString(),
      locationName: (json['location_name'] ?? json['location'])?.toString(),
      address: (json['address'] ?? json['location'] ?? json['current_address'])?.toString(),
      latitude: json['latitude']?.toString(),
      longitude: json['longitude']?.toString(),
      time: json['time']?.toString(),
      submittedBy: json['submitted_by']?.toString(),
      approval: json['approval']?.toString(),
      rejectionReason: json['rejection_reason']?.toString(),
      donorConfirmed: json['donor_confirmed'] == true ||
          json['donor_confirmed'] == 1 ||
          json['donor_confirmed']?.toString() == '1',
      adopterConfirmed: json['adopter_confirmed'] == true ||
          json['adopter_confirmed'] == 1 ||
          json['adopter_confirmed']?.toString() == '1',
    );
  }

  Map<String, dynamic> toJson() {
    Map<String, dynamic> data = {};
    if (secureMeetupId != null) data['secure_meetup_id'] = secureMeetupId;
    if (meetupId != null) data['meetup_id'] = meetupId;
    if (proofPicUrl != null) data['proof_pic_url'] = proofPicUrl;
    if (adopterIdFrontUrl != null) {
      data['adopter_id_front_url'] = adopterIdFrontUrl;
    }
    if (adopterIdBackUrl != null) {
      data['adopter_id_back_url'] = adopterIdBackUrl;
    }
    if (phoneNumber != null) data['phone_number'] = phoneNumber;
    if (currentAddress != null) data['current_address'] = currentAddress;
    if (location != null) data['location'] = location;
    if (locationName != null) data['location_name'] = locationName;
    if (address != null) data['address'] = address;
    if (latitude != null) data['latitude'] = latitude;
    if (longitude != null) data['longitude'] = longitude;
    if (time != null) data['time'] = time;
    if (submittedBy != null) data['submitted_by'] = submittedBy;
    if (approval != null) data['approval'] = approval;
    if (rejectionReason != null) data['rejection_reason'] = rejectionReason;
    data['donor_confirmed'] = donorConfirmed ? 1 : 0;
    data['adopter_confirmed'] = adopterConfirmed ? 1 : 0;

    return data;
  }
}
