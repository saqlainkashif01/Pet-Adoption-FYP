class UserProfile {
  final String? adopterId;
  final String? donorId;
  final String name;
  final String location;
  final bool isActive;
  final String? verificationStatus;
  String? phonenumber;

  UserProfile({
    this.adopterId,
    this.donorId,
    required this.name,
    required this.location,
    required this.isActive,
    this.verificationStatus,
    this.phonenumber,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      adopterId: json['adopter_id'],
      donorId: json['donor_id'],
      name: json['name'],
      location: json['location'],
      isActive: json['is_active'],
      verificationStatus: json['verification_status']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (adopterId != null) 'adopter_id': adopterId,
      if (donorId != null) 'donor_id': donorId,
      'name': name,
      'location': location,
      'is_active': isActive,
      if (verificationStatus != null) 'verification_status': verificationStatus,
    };
  }
}
