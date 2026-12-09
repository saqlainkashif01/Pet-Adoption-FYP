import 'package:hive/hive.dart';
import 'package:petadoption/models/base_model.dart';

part 'g/user.g.dart';

@HiveType(typeId: 43)
class User extends IHiveBaseModel<User> {
  @HiveField(0)
  String userId;

  @HiveField(1)
  String? email;

  @HiveField(2)
  String? phoneNumber;

  @HiveField(3)
  String? password;

  @HiveField(4)
  String? role;

  @HiveField(5)
  String? deviceId;

  @HiveField(6)
  String? profileImage;

  @HiveField(7)
  String? name;

  String? verificationStatus;
  String? orgName;
  String? registrationNumber;
  String? verificationDocUrl;
  String? trustStatus;
  bool isAdoptionRestricted;
  String? trustFlagReason;
  String? trustTier;
  int completedAdoptionsCount;
  int onTimeCheckinsCount;
  int maxOverdueDays;
  double? latitude;
  double? longitude;

  User({
    required this.userId,
    this.email,
    this.phoneNumber,
    this.password,
    this.role,
    this.deviceId,
    this.profileImage,
    this.name,
    this.verificationStatus,
    this.orgName,
    this.registrationNumber,
    this.verificationDocUrl,
    this.trustStatus,
    this.isAdoptionRestricted = false,
    this.trustFlagReason,
    this.trustTier,
    this.completedAdoptionsCount = 0,
    this.onTimeCheckinsCount = 0,
    this.maxOverdueDays = 0,
    this.latitude,
    this.longitude,
  });

  bool get isNgo => (role ?? '').trim().toLowerCase() == 'ngo';
  bool get isAdmin => (role ?? '').trim().toLowerCase() == 'admin';
  bool get isVerifiedShelter => isNgo && (verificationStatus ?? '').trim().toLowerCase() == 'verified';
  bool get isPendingShelter => isNgo && (verificationStatus ?? '').trim().toLowerCase() == 'pending';
  bool get isLessTrusted =>
      isAdoptionRestricted ||
      (trustStatus ?? '').trim().toLowerCase() == 'less_trusted' ||
      trustTier == 'less_trusted_7d' ||
      trustTier == 'restricted_30d';

  static bool _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final str = value?.toString().trim().toLowerCase();
    return str == 'true' || str == '1';
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double? _parseDouble(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  factory User.fromJson(Map<String, dynamic> json) => User(
      userId: json["user_id"]?.toString() ?? "",
      email: json["email"],
      phoneNumber: json["phone_number"],
      password: json["password"],
      role: json["role"],
      deviceId: json["device_id"],
      profileImage: json["profile_image"],
      name: json["name"],
      verificationStatus: json["verification_status"]?.toString(),
      orgName: json["org_name"]?.toString() ?? json["organization_name"]?.toString(),
      registrationNumber: json["registration_number"]?.toString(),
      verificationDocUrl: json["verification_doc_url"]?.toString(),
      trustStatus: json["trust_status"]?.toString(),
      isAdoptionRestricted: _parseBool(json["is_adoption_restricted"]),
      trustFlagReason: json["trust_flag_reason"]?.toString(),
      trustTier: json["trust_tier"]?.toString(),
      completedAdoptionsCount: _parseInt(json["completed_adoptions_count"]),
      onTimeCheckinsCount: _parseInt(json["on_time_checkins_count"]),
      maxOverdueDays: _parseInt(json["max_overdue_days"]),
      latitude: _parseDouble(json["latitude"]),
      longitude: _parseDouble(json["longitude"]));

  @override
  User fromJson(Map<String, dynamic> json) => User.fromJson(json);

  @override
  Map<String, dynamic> toJson() => {
        "user_id": userId,
        "email": email,
        "phone_number": phoneNumber,
        "password": password,
        "role": role,
        "device_id": deviceId,
        "profile_image": profileImage,
        "name": name,
        if (verificationStatus != null) "verification_status": verificationStatus,
        if (orgName != null) "org_name": orgName,
        if (registrationNumber != null) "registration_number": registrationNumber,
        if (verificationDocUrl != null) "verification_doc_url": verificationDocUrl,
        if (trustStatus != null) "trust_status": trustStatus,
        "is_adoption_restricted": isAdoptionRestricted,
        if (trustFlagReason != null) "trust_flag_reason": trustFlagReason,
        if (trustTier != null) "trust_tier": trustTier,
        "completed_adoptions_count": completedAdoptionsCount,
        "on_time_checkins_count": onTimeCheckinsCount,
        "max_overdue_days": maxOverdueDays,
      };
}
