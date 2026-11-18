class UserVerification {
  final String? cnicPic;
  final String? cnicBackPic;
  final String? verificationStatus;
  final String? rejectionReason;
  final String? proofOfResidence;
  final String? verificationId;
  final String? userId;
  final String? address;

  UserVerification({
    this.verificationId,
    this.userId,
    this.cnicPic,
    this.cnicBackPic,this.verificationStatus,this.rejectionReason,
    this.address,
    this.proofOfResidence,
  });

  factory UserVerification.fromJson(Map<String, dynamic> json) {
    return UserVerification(
      verificationId: json['verification_id']?.toString(),
      userId: json['user_id']?.toString(),
      cnicBackPic:json['cnic_back_pic'],verificationStatus:json['verification_status'],rejectionReason:json['rejection_reason'],
      cnicPic: json['cnic_pic'],
      address: json['address'],
      proofOfResidence: json['proof_of_residence'],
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

    return data;
  }

  UserVerification copyWithModel(UserVerification other) {
    return UserVerification(
      verificationId: other.verificationId ?? verificationId,
      userId: other.userId ?? userId,
      cnicPic: other.cnicPic ?? cnicPic,
      cnicBackPic:other.cnicBackPic??cnicBackPic,verificationStatus:other.verificationStatus??verificationStatus,rejectionReason:other.rejectionReason??rejectionReason,
      proofOfResidence: other.proofOfResidence ?? proofOfResidence,
      address: other.address ?? address,
    );
  }
}
