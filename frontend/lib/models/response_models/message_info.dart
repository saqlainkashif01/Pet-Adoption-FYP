class MessageInfo {
  String userId;
  String? name;
  String? email;
  String? profileImage;
  String? lastMessage;
  DateTime? messageTime;
  bool? isVerified;
  String? petId;
  String? petName;
  String? petImage;
  String? donorId;
  String? adopterId;
  String? role;
  String? petStatus;
  String? adoptedBy;
  int unreadCount;

  MessageInfo({
    required this.userId,
    this.name,
    this.email,
    this.profileImage,
    this.lastMessage,
    this.messageTime,
    this.isVerified = false,
    this.petId,
    this.petName,
    this.petImage,
    this.donorId,
    this.adopterId,
    this.role,
    this.petStatus,
    this.adoptedBy,
    this.unreadCount = 0,
  });

  factory MessageInfo.fromJson(Map<String, dynamic> json) {
    final rawVerified = json['verified'];
    return MessageInfo(
      userId: json['user_id']?.toString() ?? '',
      name: json['name']?.toString(),
      email: (json['email'] ?? json['name'])?.toString(),
      profileImage: json['profile_image']?.toString(),
      lastMessage: json['last_message']?.toString(),
      messageTime: json['message_time'] != null
          ? DateTime.tryParse(json['message_time'].toString())
          : null,
      isVerified: rawVerified == true || rawVerified == 1,
      petId: json['pet_id']?.toString(),
      petName: json['pet_name']?.toString(),
      petImage: json['pet_image']?.toString(),
      donorId: json['donor_id']?.toString(),
      adopterId: json['adopter_id']?.toString(),
      role: json['role']?.toString(),
      petStatus: json['pet_status']?.toString(),
      adoptedBy: json['adopted_by']?.toString() ?? json['adopter_id']?.toString(),
      unreadCount: int.tryParse(json['unread_count']?.toString() ?? '') ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      if (name != null) 'name': name,
      if (email != null) 'email': email,
      if (profileImage != null) 'profile_image': profileImage,
      if (lastMessage != null) 'last_message': lastMessage,
      if (messageTime != null) 'message_time': messageTime!.toIso8601String(),
      if (isVerified != null) 'verified': isVerified,
      if (petId != null) 'pet_id': petId,
      if (petName != null) 'pet_name': petName,
      if (petImage != null) 'pet_image': petImage,
      if (donorId != null) 'donor_id': donorId,
      if (adopterId != null) 'adopter_id': adopterId,
      if (role != null) 'role': role,
      if (petStatus != null) 'pet_status': petStatus,
      if (adoptedBy != null) 'adopted_by': adoptedBy,
      'unread_count': unreadCount,
    };
  }
}
