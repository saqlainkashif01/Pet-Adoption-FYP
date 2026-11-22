class NotificationItem {
  final int id;
  final int userId;
  final String? targetRole;
  final String title;
  final String message;
  final String type;
  final int? referenceId;
  bool isRead;
  final DateTime? createdAt;

  NotificationItem({
    required this.id,
    required this.userId,
    this.targetRole,
    required this.title,
    required this.message,
    this.type = 'stray_alert',
    this.referenceId,
    this.isRead = false,
    this.createdAt,
  });

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    DateTime? parsedDate;
    if (json['created_at'] != null) {
      parsedDate = DateTime.tryParse(json['created_at'].toString())?.toLocal();
    }

    int? refId;
    if (json['reference_id'] != null) {
      refId = int.tryParse(json['reference_id'].toString());
    }

    int notifId = 0;
    if (json['id'] != null) {
      notifId = int.tryParse(json['id'].toString()) ?? 0;
    }

    int uId = 0;
    if (json['user_id'] != null) {
      uId = int.tryParse(json['user_id'].toString()) ?? 0;
    }

    bool read = false;
    if (json['is_read'] != null) {
      if (json['is_read'] is bool) {
        read = json['is_read'];
      } else {
        read = json['is_read'] == 1 || json['is_read'].toString().toLowerCase() == 'true';
      }
    }

    return NotificationItem(
      id: notifId,
      userId: uId,
      targetRole: json['target_role']?.toString(),
      title: json['title']?.toString() ?? 'Notification',
      message: json['message']?.toString() ?? '',
      type: json['type']?.toString() ?? 'stray_alert',
      referenceId: refId,
      isRead: read,
      createdAt: parsedDate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'target_role': targetRole,
      'title': title,
      'message': message,
      'type': type,
      'reference_id': referenceId,
      'is_read': isRead,
      'created_at': createdAt?.toIso8601String(),
    };
  }

  bool get isStrayAlert =>
      type.toLowerCase() == 'stray_alert' || type.toLowerCase() == 'stray';

  bool get isChat => type.toLowerCase() == 'chat';

  bool get isAdoption => type.toLowerCase() == 'adoption';

  bool get isPayment => type.toLowerCase() == 'payment';

  bool get isMeetup => type.toLowerCase() == 'meetup';

  bool get isMatch => type.toLowerCase() == 'match';

  bool get isKyc => type.toLowerCase() == 'kyc';

  bool get isWelfare => type.toLowerCase() == 'welfare';

  bool get isCritical =>
      title.toLowerCase().contains('critical') ||
      message.toLowerCase().contains('critical');

  String get timeAgo {
    if (createdAt == null) return 'Just now';
    final now = DateTime.now();
    final difference = now.difference(createdAt!);

    if (difference.inSeconds < 45) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${createdAt!.day}/${createdAt!.month}/${createdAt!.year}';
    }
  }
}
