class MessageModel {
  String? messageId;
  String? senderId;
  String? receiverId;
  String? content;
  DateTime? timestamp;
  String? petId;
  String? donorId;
  String? adopterId;
  bool? isRead;

  MessageModel({
    this.messageId,
    this.senderId,
    this.receiverId,
    this.content,
    this.timestamp,
    this.petId,
    this.donorId,
    this.adopterId,
    this.isRead,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    final rawRead = json['is_read'];
    return MessageModel(
      messageId: json['message_id']?.toString(),
      senderId: json['sender_id']?.toString(),
      receiverId: json['receiver_id']?.toString(),
      content: json['content']?.toString(),
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString())
          : null,
      petId: json['pet_id']?.toString(),
      donorId: json['donor_id']?.toString(),
      adopterId: json['adopter_id']?.toString(),
      isRead: rawRead is bool
          ? rawRead
          : (rawRead != null ? rawRead.toString() == '1' : null),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (messageId != null) 'message_id': messageId,
      if (senderId != null) 'sender_id': senderId,
      if (receiverId != null) 'receiver_id': receiverId,
      if (content != null) 'content': content,
      if (timestamp != null) 'timestamp': timestamp!.toIso8601String(),
      if (petId != null && petId!.isNotEmpty) 'pet_id': petId,
      if (donorId != null && donorId!.isNotEmpty) 'donor_id': donorId,
      if (adopterId != null && adopterId!.isNotEmpty) 'adopter_id': adopterId,
      if (isRead != null) 'is_read': isRead,
    };
  }
}
