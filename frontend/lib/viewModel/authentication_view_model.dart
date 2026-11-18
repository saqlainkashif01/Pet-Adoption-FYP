// ignore_for_file: non_constant_identifier_names
import 'dart:convert'; // Required to parse JSON strings
import 'package:flutter/widgets.dart';
import 'package:petadoption/helpers/error_handler.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/request_models/userinforequest.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/services/pref_service.dart';
import 'package:petadoption/viewModel/base_view_model.dart';

import '../models/hive_models/user.dart';
import '../models/message.dart';
import '../models/request_models/login_request.dart';
import '../models/request_models/refresh_token_request.dart';
import '../models/response_models/refresh_token_response.dart';
import '../services/db_service.dart';
import '../services/http_service.dart';

class AuthenticationViewModel extends BaseViewModel {
  PrefService get _prefService => locator<PrefService>();
  IAPIService get _apiService => locator<IAPIService>();
  NavigationService get _navigationService => locator<NavigationService>();
  GlobalService get _globalService => locator<GlobalService>();
  IDialogService get _dialogService => locator<IDialogService>();

  String? _email = "";
  String? _password = "";

  String? get getEmail => _email;
  String? get getPassword => _password;
  bool showPassword = true;

  void setShowPassword() {
    showPassword = !showPassword;
    notifyListeners();
  }

  Future<void> setEmail(String email) async {
    _email = email;
  }

  Future<void> setPassword(String password) async {
    _password = password;
  }

  Future<void> _showErrorAndUnfocus(dynamic data) async {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      String errorMessage = "Invalid email or password"; // Default fallback

      try {
        if (data is Map) {
          errorMessage = data['message']?.toString() ?? errorMessage;
        } else if (data is String && data.isNotEmpty) {
          // If the string is a JSON object, parse it to extract the message
          if (data.trim().startsWith('{') && data.trim().endsWith('}')) {
            final decodedMap = jsonDecode(data);
            if (decodedMap is Map && decodedMap['message'] != null) {
              errorMessage = decodedMap['message'].toString();
            }
          } else {
            errorMessage = data;
          }
        }
      } catch (e) {
        debugPrint("Error parsing error message: $e");
      }

      // Display the clean, professional message via the unified dog-footprint dialog
      await _dialogService.showAlert(Message(
        title: 'Login Failed',
        description: errorMessage,
        okText: 'OK',
      ));
    });

    FocusManager.instance.primaryFocus?.unfocus();
  }

  void ForgotPassword(String email, String password) async {
    email = email.trim();
    try {
      await loading(true, loadingText: "Updating Password");
      await _globalService.init();
      setEmail(email);
      setPassword(password);
      debugPrint(_apiService.runtimeType.toString());
      var forgRes = await _apiService.resetPassword(LoginRequest(
        email: email,
        password: password,
      ));
      if (forgRes.errorCode == "PA0004") {
        await _dialogService.showGlassyErrorDialog(
            "If this email has an account, a password reset link has been sent. Follow the link, then sign in with your new password.");
      } else {
        await _showErrorAndUnfocus(forgRes.data);
      }
    } catch (e, s) {
      printError(error: e.toString(), stack: s.toString(), tag: tag);
    } finally {
      await loading(false);
      notifyListeners();
    }
  }

  String tag = "Authentication view Model";

  void gotoLogin() {
    _navigationService.pushReplacementNamed(Routes.login,
        args: TransitionType.slideLeft);
  }

  void Login(String email, String password) async {
    if (busy) return;
    try {
      await setBusy(true);
      await _globalService.init();
      setEmail(email);
      setPassword(password);
      debugPrint(_apiService.runtimeType.toString());
      var loginRes = await _apiService.login(LoginRequest(
        email: email,
        password: password,
      ));
      if (loginRes.errorCode == "PA0004") {
        RefreshTokenResponse response =
            RefreshTokenResponse.fromJson(loginRes.data);
        if ((response.accessToken ?? "").isNotEmpty) {
          await _prefService.setString(
              PrefKey.token, response.accessToken ?? "");
          await _prefService.setString(
              PrefKey.refreshToken, response.refreshToken ?? "");

          var tokenStartTime = DateTime.now().toString();
          await _prefService.setString(PrefKey.tokenStartTime, tokenStartTime);
          await _prefService.setString(
              PrefKey.tokenExpiresIn,
              DateTime.now()
                  .add(Duration(
                      seconds:
                          int.tryParse(response.expiresIn.toString()) ?? 3600))
                  .toIso8601String());

          User? userResponse = response.user;

          // Fail-safe: Try to extract user from raw data map if model parsing was incomplete
          if (userResponse == null &&
              loginRes.data is Map &&
              loginRes.data['user'] != null) {
            try {
              userResponse = User.fromJson(
                  Map<String, dynamic>.from(loginRes.data['user']));
              debugPrint(
                  "✅ Extracted user from raw data map. Role: ${userResponse.role}");
            } catch (e) {
              debugPrint("❌ Error parsing user from data map: $e");
            }
          }

          if (userResponse != null) {
            debugPrint(
                "✅ Found user profile. Role: ${userResponse.role}. Skipping extra fetch.");
            await locator<IHiveService<User>>().deleteAllAndAdd(userResponse);
            _globalService.setuser(userResponse);
            await _prefService.setBool(PrefKey.isSetupComplete, false);
            await _prefService.setBool(PrefKey.isLoggedIn, true);
            setEmail("");
            setPassword("");
            _globalService.log('Client ($email) Login Success');
            _gotoNextPage(userResponse);
          } else {
            debugPrint(
                "📡 Profile missing in login response. Attempting legacy fetch...");
            var userRes =
                await _apiService.userInfo(UserInfoRequest(email: email));
            if (userRes.errorCode == "PA0004") {
              userResponse = User.fromJson(userRes.data);
              await locator<IHiveService<User>>().deleteAllAndAdd(userResponse);
              _globalService.setuser(userResponse);
              await _prefService.setBool(PrefKey.isSetupComplete, false);
              await _prefService.setBool(PrefKey.isLoggedIn, true);
              _gotoNextPage(userResponse);
            } else {
              debugPrint(
                  "❌ CRITICAL: Could not find user profile after login (404 on email fetch).");
              await _showErrorAndUnfocus(
                  "Login successful, but profile could not be loaded. Check backend routes.");
            }
          }
        } else {
          await _showErrorAndUnfocus(loginRes.data);

          _globalService.log('Client ($email) Login Fail');
        }
      } else {
        await _showErrorAndUnfocus(loginRes.data);
        _globalService.log('Client ($email) Login Fail');
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occured When Client ($email) Login", e.toString(), s);
      debugPrint(e.toString());
      await _dialogService.showAlert(Message(
        title: 'Login Error',
        description:
            'Could not sign in right now. Please check your connection and try again.',
        okText: 'OK',
      ));
    } finally {
      await setBusy(false);
    }
  }

  Future<RefreshTokenResponse?> renewUserToken(User usr) async {
    try {
      var refreshRes = await _apiService.refreshToken(RefreshTokenRequest(
          RefreshToken: await _prefService.getString(PrefKey.refreshToken)));
      if (refreshRes.errorCode == "PA0004") {
        RefreshTokenResponse response =
            RefreshTokenResponse.fromJson(refreshRes.data);
        if ((response.accessToken ?? "").isNotEmpty) {
          return response;
        }
      }
      await _dialogService.showApiError(refreshRes.data);
    } catch (e, s) {
      _globalService.logError(
          "Error Occured When Renew User Token", e.toString(), s);
      debugPrint(e.toString());
    }
    return null;
  }

  void gotoSignup() {
    _navigationService.pushNamedAndRemoveUntil(
      Routes.signup,
      args: TransitionType.fade,
    );
  }

  void gotoForgotPassword() {
    _navigationService.pushNamed(
      data: null,
      Routes.forgotpassword,
      args: TransitionType.slideRight,
    );
  }

  void _gotoNextPage(User? userResponse) async {
    try {
      if (userResponse == null) {
        debugPrint("⚠️ userResponse is null, logging out...");
        await logout();
        await _navigationService.pushNamedAndRemoveUntil(
          Routes.login,
          args: TransitionType.fade,
        );
        return;
      }

      String role = userResponse.role?.toLowerCase() ?? "";
      debugPrint("🚀 Navigating based on role: $role");

      switch (role) {
        case "admin":
          {
            _navigationService.pushNamedAndRemoveUntil(
              Routes.admin,
              args: TransitionType.fade,
            );
          }
          break;
        case "adopter":
        case "donor":
          {
            _navigationService.pushNamedAndRemoveUntil(
              Routes.home,
              args: TransitionType.fade,
            );
          }
          break;
        default:
          {
            debugPrint("⚠️ Unknown role '$role', defaulting to home");
            _navigationService.pushNamedAndRemoveUntil(
              Routes.home,
              args: TransitionType.fade,
            );
          }
      }
    } catch (e) {
      debugPrint("Error Occured Startup ViewModel ${e.toString()}");
    }
  }

  Future<bool> logout({bool confirm = true}) async {
    try {
      await loading(true);

      final refreshToken = await _prefService.getString(PrefKey.refreshToken);
      try {
        await locator<HttpService>()
            .postData('api/users/logout', {'token': refreshToken});
      } catch (_) {/* Local logout must still work while offline. */}
      await _prefService.setString(PrefKey.refreshToken, "");
      await _prefService.setBool(PrefKey.isLoggedIn, false);

      await _prefService.setString(PrefKey.token, "");
      await _prefService.setString(PrefKey.tokenExpiresIn, "");
      await _prefService.setString(PrefKey.tokenStartTime, "");

      _globalService.setuser(null);
      await locator<IHiveService<User>>().deleteAll();

      _navigationService.pushNamedAndRemoveUntil(
        Routes.login,
        args: TransitionType.fade,
      );
    } catch (e, s) {
      _globalService.logError("Error Occured When Logout", e.toString(), s);
      debugPrint(e.toString());
    } finally {
      await setBusy(false);
    }
    return true;
  }
}
