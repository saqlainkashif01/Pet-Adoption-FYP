import 'package:petadoption/models/base_model.dart';
import 'package:petadoption/models/hive_models/user.dart';

class RefreshTokenResponse extends IBaseModel<RefreshTokenResponse> {
  bool? success;
  String? message;
  String? accessToken;
  String? refreshToken;
  String? expiresIn;
  User? user; // Added user field to capture user info from login response

  RefreshTokenResponse({
    this.success,
    this.message,
    this.accessToken,
    this.refreshToken,
    this.expiresIn,
    this.user,
  });

  factory RefreshTokenResponse.fromJson(Map<String, dynamic> json) =>
      RefreshTokenResponse(
        success: json["success"],
        message: json["message"],
        accessToken: json["accessToken"],
        refreshToken: json["refreshToken"],
        expiresIn: json["expiresIn"]?.toString(),
        user: json["user"] != null ? User.fromJson(json["user"]) : null,
      );

  @override
  RefreshTokenResponse fromJson(Map<String, dynamic> json) =>
      RefreshTokenResponse.fromJson(json);

  @override
  Map<String, dynamic> toJson() => {
        "success": success,
        "message": message,
        "accessToken": accessToken,
        "refreshToken": refreshToken,
        "expiresIn": expiresIn,
        "user": user?.toJson(),
      };
}
