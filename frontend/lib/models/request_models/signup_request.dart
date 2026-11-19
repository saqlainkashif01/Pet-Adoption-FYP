class SignupRequest {
  final String email;
  final String phoneNumber;
  final String role;
  final String password;
  final String deviceId;
  final String name;
  final String? firebaseUid;
  final String? orgName;
  final String? registrationNumber;
  final String? verificationDocUrl;

  SignupRequest({
    required this.email,
    required this.phoneNumber,
    required this.role,
    required this.password,
    required this.deviceId,
    required this.name,
    this.firebaseUid,
    this.orgName,
    this.registrationNumber,
    this.verificationDocUrl,
  });

  factory SignupRequest.fromJson(Map<String, dynamic> json) {
    return SignupRequest(
      email: json['email'],
      phoneNumber: json['phone_number'],
      role: json['role'],
      password: json['password'],
      deviceId: json['device_id'],
      name: json['name'],
      firebaseUid: json['firebase_uid'],
      orgName: json['org_name'],
      registrationNumber: json['registration_number'],
      verificationDocUrl: json['verification_doc_url'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'email': email,
      'phone_number': phoneNumber,
      'role': role,
      'password': password,
      'device_id': deviceId,
      'name': name,
      if (firebaseUid != null) 'firebase_uid': firebaseUid,
      if (orgName != null) 'org_name': orgName,
      if (registrationNumber != null) 'registration_number': registrationNumber,
      if (verificationDocUrl != null) 'verification_doc_url': verificationDocUrl,
    };
  }
}