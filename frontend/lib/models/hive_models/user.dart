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
  });

  bool get isNgo => (role ?? '').trim().toLowerCase() == 'ngo';
  bool get isAdmin => (role ?? '').trim().toLowerCase() == 'admin';
  bool get isVerifiedShelter => isNgo && (verificationStatus ?? '').trim().toLowerCase() == 'verified';
  bool get isPendingShelter => isNgo && (verificationStatus ?? '').trim().toLowerCase() == 'pending';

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
      verificationDocUrl: json["verification_doc_url"]?.toString());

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
      };
}
