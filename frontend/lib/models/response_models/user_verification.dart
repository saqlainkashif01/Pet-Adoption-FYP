class UserVerification {
  final String? cnicPic;
  final String? cnicBackPic;
  final String? verificationStatus;
  final String? rejectionReason;
  final String? proofOfResidence;
  final String? verificationId;
  final String? userId;
  final String? address;
  final bool? isRescuer;
  final String? organizationName;
  final String? cnicNumber;

  UserVerification({
    this.verificationId,
    this.userId,
    this.cnicPic,
    this.cnicBackPic,
    this.verificationStatus,
    this.rejectionReason,
    this.address,
    this.proofOfResidence,
    this.isRescuer,
    this.organizationName,
    this.cnicNumber,
  });

  factory UserVerification.fromJson(Map<String, dynamic> json) {
    return UserVerification(
      verificationId: json['verification_id']?.toString(),
      userId: json['user_id']?.toString(),
      cnicBackPic: json['cnic_back_pic'],
      verificationStatus: json['verification_status'],
      rejectionReason: json['rejection_reason'],
      cnicPic: json['cnic_pic'],
      address: json['address'],
      proofOfResidence: json['proof_of_residence'],
      isRescuer: json['is_rescuer'] == 1 || json['is_rescuer'] == true,
      organizationName: json['organization_name']?.toString(),
      cnicNumber: json['cnic_number']?.toString() ?? json['cnicNumber']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {};
    if (verificationId != null) data['verification_id'] = verificationId;
    if (userId != null) data['user_id'] = userId;
    if (cnicPic != null) data['cnic_pic'] = cnicPic;
    if (address != null) data['address'] = address;
    if (proofOfResidence != null) {
      data['proof_of_residence'] = proofOfResidence;
    }
    if (isRescuer != null) data['is_rescuer'] = isRescuer;
    if (organizationName != null) data['organization_name'] = organizationName;
    if (cnicNumber != null) data['cnic_number'] = cnicNumber;

    return data;
  }

  UserVerification copyWithModel(UserVerification other) {
    return UserVerification(
      verificationId: other.verificationId ?? verificationId,
      userId: other.userId ?? userId,
      cnicPic: other.cnicPic ?? cnicPic,
      cnicBackPic: other.cnicBackPic ?? cnicBackPic,
      verificationStatus: other.verificationStatus ?? verificationStatus,
      rejectionReason: other.rejectionReason ?? rejectionReason,
      address: other.address ?? address,
      proofOfResidence: other.proofOfResidence ?? proofOfResidence,
      isRescuer: other.isRescuer ?? isRescuer,
      organizationName: other.organizationName ?? organizationName,
      cnicNumber: other.cnicNumber ?? cnicNumber,
    );
  }
}
