class SignupRequest {
  final String email;
  final String phoneNumber;
  final String role;
  final String password;
  final String deviceId;
  final String name;
  final String? firebaseUid;

  SignupRequest({
    required this.email,
    required this.phoneNumber,
    required this.role,
    required this.password,
    required this.deviceId,
    required this.name,
    this.firebaseUid,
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
      'firebase_uid': firebaseUid,
    };
  }
}