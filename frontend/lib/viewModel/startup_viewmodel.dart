import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/db_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/services/pref_service.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import '../models/request_models/refresh_token_request.dart';
import '../models/response_models/refresh_token_response.dart';

class StartupViewModel extends BaseViewModel {
  PrefService get _prefService => locator<PrefService>();
  NavigationService get _navigationService => locator<NavigationService>();
  IAPIService get _apiService => locator<IAPIService>();
  GlobalService get _globalService => locator<GlobalService>();

  bool checkVersion = true;
  bool _isStartupCompleted = false; // Flag to prevent timeout race conditions

  Future<String> fetchServerUrl() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('production')
          .get()
          .timeout(const Duration(seconds: 5));

      if (doc.exists) {
        return doc.data()?['server_url'] ?? '';
      } else {
        print('Config not found - using default');
        return '';
      }
    } catch (e) {
      print('Error fetching server URL: $e');
      return '';
    }
  }

  Future doStartupLogic(BuildContext context) async {
    _isStartupCompleted = false;

    // Set a safe timeout to prevent infinite loading (15 seconds)
    final startupTimer = Timer(const Duration(seconds: 15), () {
      if (!_isStartupCompleted) {
        _isStartupCompleted = true;
        print("⚠️ Startup timeout - forcing navigation to login");
        _navigationService.pushNamedAndRemoveUntil(
          Routes.login,
          args: TransitionType.fade,
        );
      }
    });

    try {
      await loading(true);
      await Future.delayed(const Duration(milliseconds: 100));

      // Check if user is logged in
      bool isLoggedIn = await _prefService.getBool(PrefKey.isLoggedIn);

      if (!isLoggedIn) {
        print("User not logged in - redirecting to login");
        _isStartupCompleted = true;
        _navigationService.pushNamedAndRemoveUntil(
          Routes.login,
          args: TransitionType.fade,
        );
        return;
      }

      // User is logged in, check token expiry
      String expiresIn = await _prefService.getString(PrefKey.tokenExpiresIn);

      if (expiresIn.isEmpty) {
        print("⚠️ No expiry token found - redirecting to login");
        _isStartupCompleted = true;
        await logout();
        return;
      }

      final legacySeconds = int.tryParse(expiresIn);
      final started = DateTime.tryParse(
          await _prefService.getString(PrefKey.tokenStartTime));
      final expiryDateTime = DateTime.tryParse(expiresIn) ??
          (legacySeconds != null && started != null
              ? started.add(Duration(seconds: legacySeconds))
              : DateTime.fromMillisecondsSinceEpoch(0));
      int remainingSeconds =
          expiryDateTime.difference(DateTime.now()).inSeconds;

      if (remainingSeconds <= 60) {
        // Less than or equal to 8 hours remaining - refresh token
        String token = await _prefService.getString(PrefKey.refreshToken);

        if (token.isEmpty) {
          print("⚠️ Refresh token empty - redirecting to login");
          _isStartupCompleted = true;
          await logout();
          return;
        }

        try {
          var refreshRes = await _apiService
              .refreshToken(
                RefreshTokenRequest(RefreshToken: token),
              )
              .timeout(const Duration(seconds: 10));

          if (refreshRes.errorCode == "PA0004") {
            if (_isStartupCompleted) return;
            // 🚀 FIXED: Parse response map correctly instead of direct casting
            RefreshTokenResponse response =
                RefreshTokenResponse.fromJson(refreshRes.data);

            if ((response.accessToken ?? "").isNotEmpty) {
              await _prefService.setString(
                  PrefKey.token, response.accessToken ?? "");
              await _prefService.setString(
                  PrefKey.refreshToken, response.refreshToken ?? "");

              // Update with new expiry timestamp
              DateTime newExpiryTime = DateTime.now().add(
                Duration(
                    seconds:
                        int.tryParse(response.expiresIn.toString()) ?? 3600),
              );

              await _prefService.setString(
                  PrefKey.tokenExpiresIn, newExpiryTime.toString());
              await _prefService.setString(
                  PrefKey.tokenStartTime, DateTime.now().toString());

              _isStartupCompleted = true;
              await _gotoNextPage();
            } else {
              _isStartupCompleted = true;
              await logout();
            }
          } else if (refreshRes.statusCode == 401 ||
              refreshRes.statusCode == 403) {
            _isStartupCompleted = true;
            await logout();
          } else {
            throw StateError(
                'Could not renew the session. Check that the local server is running, then sign in again.');
          }
        } catch (e) {
          print("❌ Token refresh error: $e");
          if (_isStartupCompleted) return;
          _isStartupCompleted = true;
          _navigationService.pushNamedAndRemoveUntil(Routes.login,
              args: TransitionType.fade);
        }
      } else {
        // Token still valid, proceed to next page
        _isStartupCompleted = true;
        await _gotoNextPage();
      }
    } catch (e, stack) {
      debugPrint("❌ Startup error: $e");
      debugPrint("Stack: $stack");
      _isStartupCompleted = true;
      _navigationService.pushNamedAndRemoveUntil(
        Routes.login,
        args: TransitionType.fade,
      );
    } finally {
      startupTimer.cancel();
      await loading(false);
    }
  }

  Future<bool> logout({bool confirm = true}) async {
    try {
      await loading(true);

      await _prefService.setBool(PrefKey.isLoggedIn, false);
      await _prefService.setString(PrefKey.token, "");
      await _prefService.setString(PrefKey.tokenExpiresIn, "");
      await _prefService.setString(PrefKey.tokenStartTime, "");
      await _prefService.setString(PrefKey.refreshToken, "");

      _globalService.setuser(null);
      await locator<IHiveService<User>>().deleteAll();

      _isStartupCompleted = true;
      _navigationService.pushNamedAndRemoveUntil(
        Routes.login,
        args: TransitionType.fade,
      );
    } catch (e, s) {
      _globalService.logError("Error Occured When Logout", e.toString(), s);
      debugPrint(e.toString());
    } finally {
      await loading(false);
    }
    return true;
  }

  Future<void> _gotoNextPage() async {
    try {
      // Get user from Hive storage
      User? userResponse =
          await locator<IHiveService<User>>().getFirstOrDefault();

      if (userResponse == null) {
        print("⚠️ No user found - redirecting to signup");
        _navigationService.pushNamedAndRemoveUntil(
          Routes.signup,
          args: TransitionType.fade,
        );
        return;
      }

      // Set user in global service
      _globalService.setuser(userResponse);
      print("✅ User found: ${userResponse.email}, Role: ${userResponse.role}");

      // 🚀 FIXED: Normalize role to lowercase to handle both "Admin"/"admin", "Adopter"/"adopter", etc.
      String role = userResponse.role?.toLowerCase() ?? "";

      // Navigate based on user role
      switch (role) {
        case "admin":
          print("✅ Navigating to Admin dashboard");
          _navigationService.pushNamedAndRemoveUntil(
            Routes.admin,
            args: TransitionType.fade,
          );
          break;

        case "adopter":
        case "donor":
          print("✅ Navigating to Home");
          _navigationService.pushNamedAndRemoveUntil(
            Routes.home,
            args: TransitionType.fade,
          );
          break;

        default:
          print(
              "⚠️ Unknown role: ${userResponse.role} - redirecting to signup");
          _navigationService.pushNamedAndRemoveUntil(
            Routes.signup,
            args: TransitionType.fade,
          );
      }
    } catch (e, s) {
      debugPrint("❌ Error in _gotoNextPage: ${e.toString()}");
      debugPrint("Stack: ${s.toString()}");
      await loading(false);

      // Fallback to signup on error
      _navigationService.pushNamedAndRemoveUntil(
        Routes.signup,
        args: TransitionType.fade,
      );
    }
  }
}
