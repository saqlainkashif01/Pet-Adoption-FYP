import 'dart:convert';
import 'dart:math';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/request_models/signup_request.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/http_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/services/pref_service.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import '../models/hive_models/user.dart';
import '../models/request_models/login_request.dart';
import '../models/request_models/refresh_token_request.dart';
import '../models/response_models/refresh_token_response.dart';
import '../services/db_service.dart';

class SignupViewModel extends BaseViewModel {
  PrefService get _prefService => locator<PrefService>();
  IAPIService get _apiService => locator<IAPIService>();
  HttpService get _httpService => locator<HttpService>();
  NavigationService get _navigationService => locator<NavigationService>();
  GlobalService get _globalService => locator<GlobalService>();
  IDialogService get _dialogService => locator<IDialogService>();

  bool showPassword = true;
  String deviceId = "";

  // 🚀 Added explicit busy state tracking for the CustomButton loader
  bool _isBusy = false;
  bool get isBusy => _isBusy;

  // NGO / Animal Shelter Registration toggle & state
  bool _isNgo = false;
  bool get isNgo => _isNgo;

  AutovalidateMode _autoValidateMode = AutovalidateMode.disabled;
  AutovalidateMode get autoValidateMode => _autoValidateMode;

  String? signupError;

  void clearSignupError() {
    if (signupError != null) {
      signupError = null;
      notifyListeners();
    }
  }

  void setAutoValidateMode(AutovalidateMode mode) {
    if (_autoValidateMode != mode) {
      _autoValidateMode = mode;
      notifyListeners();
    }
  }

  void resetAutoValidate() {
    signupError = null;
    if (_autoValidateMode != AutovalidateMode.disabled) {
      _autoValidateMode = AutovalidateMode.disabled;
      notifyListeners();
    }
  }

  Future<bool> checkAvailability({required String email, required String phoneNumber}) async {
    try {
      final res = await _apiService.checkAvailability(email: email, phone: phoneNumber);
      if (res.errorCode == "PA0004" && (res.statusCode == 200 || res.statusCode == 201)) {
        signupError = null;
        notifyListeners();
        return true;
      }

      String message = "This email or phone number is already registered.";
      if (res.data is Map && res.data['message'] != null) {
        message = res.data['message'].toString();
      } else if (res.data is String && res.data.isNotEmpty) {
        try {
          final decoded = jsonDecode(res.data);
          if (decoded is Map && decoded['message'] != null) {
            message = decoded['message'].toString();
          } else {
            message = res.data;
          }
        } catch (_) {
          message = res.data;
        }
      }

      signupError = message;
      notifyListeners();
      _dialogService.showBeautifulToast(message);
      return false;
    } catch (e) {
      debugPrint("Error checking availability: $e");
      return true;
    }
  }

  void setIsNgo(bool value) {
    _isNgo = value;
    if (_isNgo) {
      role = 'ngo';
    } else {
      role = 'Adopter';
    }
    signupError = null;
    _autoValidateMode = AutovalidateMode.disabled;
    notifyListeners();
  }

  String? certificatePath;
  Uint8List? certificateBytes;
  String? certificateFileName;

  Future<void> pickCertificate() async {
    try {
      final picker = ImagePicker();
      final photo = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (photo != null) {
        certificatePath = photo.path;
        certificateBytes = await photo.readAsBytes();
        certificateFileName = photo.name;
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Failed to pick certificate: $e");
    }
  }

  void clearCertificate() {
    certificatePath = null;
    certificateBytes = null;
    certificateFileName = null;
    notifyListeners();
  }

  void setShowPassword() {
    showPassword = !showPassword;
    notifyListeners();
  }

  String generateUniqueId(String role) {
    final now = DateTime.now();
    final random = Random();
    final dateTimeString = '${now.year}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}'
        '${now.second.toString().padLeft(2, '0')}'
        '${now.millisecond.toString().padLeft(3, '0')}';

    final randomString = List.generate(4, (_) => random.nextInt(9)).join();
    return '${role}_$dateTimeString$randomString';
  }

  String? _email = "";
  String? _password = "";

  List<String> roles = ["Adopter", "Donor"];
  String role = "Adopter";

  String? get getEmail => _email;
  String? get getPassword => _password;

  void setEmail(String email) {
    _email = email;
  }

  void setPassword(String password) {
    _password = password;
  }

  // ==========================================
  // UPDATED FYP SIGNUP FUNCTION (GATEKEEPER)
  // ==========================================
  Future<bool> Signup(
      String email, String password, String phoneNumber, String name,
      {bool fromQuestionnaire = false,
      String? orgName,
      String? registrationNumber}) async {
    if (_isBusy) return false;
    email = email.trim().toLowerCase();
    phoneNumber = phoneNumber.trim();
    name = name.trim();
    if (name.isEmpty) {
      _dialogService.showBeautifulToast('Enter Your Name Please');
      return false;
    }
    if (name.length < 3) {
      _dialogService.showBeautifulToast('Name must be at least 3 characters');
      return false;
    }

    if (_isNgo) {
      if (orgName == null || orgName.trim().isEmpty) {
        _dialogService.showBeautifulToast('Please enter the shelter or NGO name');
        return false;
      }
      if (registrationNumber == null || registrationNumber.trim().isEmpty) {
        _dialogService.showBeautifulToast('Please enter the registration number');
        return false;
      }
      if (certificatePath == null && certificateBytes == null) {
        _dialogService.showBeautifulToast('Please upload the shelter registration certificate photo');
        return false;
      }
    }

    String? emailError = validateEmail(email);
    String? passError = validatePassword(password);
    String? phoneError = validatePhone(phoneNumber);

    if (emailError != null || passError != null || phoneError != null) {
      _dialogService.showBeautifulToast(emailError ?? passError ?? phoneError!);
      return false; // Stop signup if validation fails
    }

    try {
      _isBusy = true;
      notifyListeners();

      clearSignupError();
      final isAvailable = await checkAvailability(email: email, phoneNumber: phoneNumber);
      if (!isAvailable) {
        _isBusy = false;
        notifyListeners();
        return false;
      }

      // --- 1. FIREBASE AUTH SIGNUP ---
      debugPrint("🔥 Attempting Firebase Auth Signup for: $email");

      firebase_auth.UserCredential userCredential;
      try {
        userCredential = await firebase_auth.FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);
      } on firebase_auth.FirebaseAuthException catch (e) {
        String errorMessage = e.message ?? "Authentication failed";
        if (e.code == 'email-already-in-use') {
          // Resume a signup interrupted after Firebase accepted the account.
          // Prove ownership before trying to create the SQL profile again.
          try {
            userCredential = await firebase_auth.FirebaseAuth.instance
                .signInWithEmailAndPassword(email: email, password: password);
          } on firebase_auth.FirebaseAuthException {
            _dialogService.showBeautifulToast(
                'This email is registered. Sign in or reset your password.');
            return false;
          }
        } else {
          _dialogService.showBeautifulToast(errorMessage);
          return false;
        }
      }

      String? firebaseUid = userCredential.user?.uid;
      debugPrint("✅ Firebase Auth Success. UID: $firebaseUid");

      // --- Optional Certificate Upload for Shelter ---
      String? docUrl;
      if (_isNgo && (certificatePath != null || certificateBytes != null)) {
        try {
          final streamed = await _httpService.sendMultipartWithImage(
            'POST',
            'api/auth/upload-doc',
            {},
            filePath: certificatePath,
            bytes: certificateBytes,
            fieldName: 'certificate',
          );
          final resStr = await streamed.stream.bytesToString();
          final resJson = json.decode(resStr);
          if (resJson['success'] == true && resJson['data'] != null) {
            docUrl = resJson['data']['url']?.toString();
          }
        } catch (e) {
          debugPrint("Certificate upload warning: $e");
        }
      }

      // --- 2. BACKEND DATABASE SIGNUP ---
      await _globalService.init();
      setEmail(email);
      setPassword(password);

      final effectiveRole = _isNgo ? 'ngo' : role;
      var signupRes = await _apiService.signUp(SignupRequest(
        email: email,
        password: password,
        phoneNumber: phoneNumber,
        role: effectiveRole,
        deviceId: generateUniqueId(effectiveRole),
        name: name,
        firebaseUid: firebaseUid,
        orgName: _isNgo ? orgName?.trim() : null,
        registrationNumber: _isNgo ? registrationNumber?.trim() : null,
        verificationDocUrl: _isNgo ? docUrl : null,
      ));

      // Account creation and login
      if (signupRes.errorCode == "PA0004" || signupRes.statusCode == 409) {
        if (_isNgo) {
          clearCertificate();
          _dialogService.showBeautifulToast(
            signupRes.statusCode == 409
                ? "This shelter account is already registered. Please sign in."
                : "Shelter registration submitted! Your account is pending Admin verification.",
          );
          _navigationService.pushNamedAndRemoveUntil(Routes.login,
              args: TransitionType.fade);
          return true;
        }

        var loginRes = await _apiService.login(LoginRequest(
          email: email,
          password: password,
        ));

        if (loginRes.errorCode == "PA0004" && loginRes.data != null) {
          RefreshTokenResponse response =
              RefreshTokenResponse.fromJson(loginRes.data);
          if ((response.accessToken ?? "").isNotEmpty) {
            await _prefService.setString(
                PrefKey.token, response.accessToken ?? "");
            await _prefService.setString(
                PrefKey.refreshToken, response.refreshToken ?? "");

            var tokenStartTime = DateTime.now().toString();
            await _prefService.setString(
                PrefKey.tokenStartTime, tokenStartTime);
            await _prefService.setString(
                PrefKey.tokenExpiresIn,
                DateTime.now()
                    .add(Duration(
                        seconds: int.tryParse(response.expiresIn.toString()) ??
                            3600))
                    .toIso8601String());

            User? userResponse = response.user;
            if (userResponse == null &&
                loginRes.data is Map &&
                loginRes.data['user'] != null) {
              try {
                userResponse = User.fromJson(
                    Map<String, dynamic>.from(loginRes.data['user']));
              } catch (_) {}
            }

            if (userResponse != null) {
              await locator<IHiveService<User>>().deleteAllAndAdd(userResponse);
              _globalService.setuser(userResponse);
            }

            await _prefService.setBool(PrefKey.isLoggedIn, true);
            setEmail("");
            setPassword("");

            if (!fromQuestionnaire) {
              _dialogService.showBeautifulToast(signupRes.statusCode == 409
                  ? "This account already exists. Welcome back, $name!"
                  : "Account created successfully! Welcome, $name.");
              _navigationService.pushNamedAndRemoveUntil(Routes.home,
                  args: TransitionType.fade);
            }
            return true;
          }
        }

        if (!fromQuestionnaire) {
          _dialogService.showBeautifulToast(signupRes.statusCode == 409
              ? "This account already exists. Please sign in."
              : "Account created successfully. Please sign in.");
          _navigationService.pushNamedAndRemoveUntil(Routes.login,
              args: TransitionType.fade);
        }
        return true;
      } else {
        String errorMessage = "Signup Failed";
        if (signupRes.data != null) {
          try {
            final dataObj = signupRes.data is Map
                ? signupRes.data
                : json.decode(signupRes.data.toString());
            if (dataObj is Map && dataObj['message'] != null) {
              errorMessage = dataObj['message'].toString();
            } else {
              errorMessage = signupRes.data.toString();
            }
          } catch (_) {
            errorMessage = signupRes.data.toString();
          }
        }
        _dialogService.showBeautifulToast(errorMessage);
        return false;
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occurred When Client ($email) Signup", e.toString(), s);
      _dialogService.showBeautifulToast("An unexpected error occurred.");
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<RefreshTokenResponse?> renewUserToken(User usr) async {
    try {
      var refreshRes = await _apiService.refreshToken(RefreshTokenRequest(
          RefreshToken: await _prefService.getString(PrefKey.refreshToken)));
      if (refreshRes.errorCode == "PA0004") {
        RefreshTokenResponse response =
            RefreshTokenResponse.fromJson(refreshRes.data);
        if (response.accessToken != null && response.accessToken!.isNotEmpty) {
          return response;
        }
      } else {
        _dialogService.showApiError(refreshRes.data);
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occurred When Renew User Token", e.toString(), s);
      debugPrint(e.toString());
    }
    return null;
  }

  void gotoLogin() {
    _navigationService.pushNamedAndRemoveUntil(
      Routes.login,
      args: TransitionType.fade,
    );
  }

  void setRole(String roleParam) {
    role = roleParam;
    notifyListeners();
  }

  // ==========================================
  // PHASE 1: PRE-CHECK ONLY (No Backend Creation)
  // ==========================================
  Future<bool> registerBaseUserOnly({
    required String email,
    required String password,
    required String phoneNumber,
    required String name,
  }) async {
    email = email.trim();
    phoneNumber = phoneNumber.trim();
    name = name.trim();
    if (name.isEmpty) {
      _dialogService.showBeautifulToast('Enter Your Name Please');
      return false;
    }
    if (name.length < 3) {
      _dialogService.showBeautifulToast('Name must be at least 3 characters');
      return false;
    }

    String? emailError = validateEmail(email);
    String? passError = validatePassword(password);
    String? phoneError = validatePhone(phoneNumber);

    if (emailError != null || passError != null || phoneError != null) {
      _dialogService.showBeautifulToast(emailError ?? passError ?? phoneError!);
      return false;
    }

    try {
      _isBusy = true;
      notifyListeners();

      final isAvailable = await checkAvailability(email: email, phoneNumber: phoneNumber);
      if (!isAvailable) {
        return false;
      }
      return true;
    } catch (e) {
      debugPrint("Pre-check error: $e");
      return true;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  // Validation helper methods
  String? validateEmail(String? email) {
    if (email == null || email.trim().isEmpty) {
      return "Email is required";
    }
    final emailRegex =
        RegExp(r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$");
    if (!emailRegex.hasMatch(email.trim())) {
      return "Please enter a valid email address";
    }
    return null;
  }

  String? validatePassword(String? password) {
    if (password == null || password.isEmpty) {
      return "Password is required";
    }
    if (password.length > 72) {
      return "Password must be at most 72 characters";
    }
    // Min 8 chars, 1 uppercase, 1 lowercase, 1 number, 1 special character
    final passwordRegex = RegExp(
        r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]{8,72}$');
    if (!passwordRegex.hasMatch(password)) {
      return "Use 8+ characters with upper & lowercase letters, a number, and a symbol";
    }
    return null;
  }

  String? validatePhone(String? phone) {
    if (phone == null || phone.trim().isEmpty) {
      return "Phone number is required";
    }
    // Matches Pakistani mobile numbers (e.g., 03123456789)
    final phoneRegex = RegExp(r'^03[0-9]{9}$');
    if (!phoneRegex.hasMatch(phone.trim())) {
      return "Enter a valid phone number (e.g., 03123456789)";
    }
    return null;
  }

}
