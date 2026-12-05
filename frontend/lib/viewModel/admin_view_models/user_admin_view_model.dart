import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/message.dart';
import 'package:petadoption/models/request_models/delete_user.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/models/response_models/user_profile.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/services/pref_service.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import 'package:petadoption/viewModel/startup_viewmodel.dart';

import '../../views/modals/admin_modals/user_edit_modal.dart';
import '../../views/modals/admin_modals/userlink_modal.dart';

class UserAdminViewModel extends BaseViewModel {
  // ignore: unused_element
  PrefService get _prefService => locator<PrefService>();
  NavigationService get _navigationService => locator<NavigationService>();
  IDialogService get _dialogService => locator<IDialogService>();
  IAPIService get _apiService => locator<IAPIService>();
  // ignore: unused_element
  StartupViewModel get _startModel => locator<StartupViewModel>();
  GlobalService get _globalService => locator<GlobalService>();

  List<User>? users;
  List<User>? filteredUsers;
  String selectedRoleFilter = 'All';
  String _searchPattern = '';

  bool isAdmin() {
    return _globalService.getuser()?.role.toString().toLowerCase() == "admin";
  }

  List<String> roles = ["Adopter", "Donor", "Admin"];
  String role = "Adopter";
  void setRole(String role) {
    this.role = role;
    notifyListeners();
  }

  String? path;
  void removeImagePath() {
    path = null;
    notifyListeners();
  }

  Future<void> updateUserImage(String userId) async {
    if (path != null) {
      final status = await _apiService.uploadProfileImage(path!, userId);
      if (status.data != null) {
        debugPrint("Upload success: ${status.data}");
      } else {
        debugPrint("Upload failed: ${status.errorCode}");
      }
    }
  }

  Future<void> savePetImagePath() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile == null) return;
    path = pickedFile.path;

    notifyListeners();
  }

  Future<bool> restoreTrustedStatus(User user) async {
    try {
      loading(true);
      final res = await _apiService.updateUserTrustStatus(
        user.userId,
        trustStatus: 'trusted',
      );
      if (res.errorCode == "PA0004") {
        await getUsers();
        _dialogService.showBeautifulToast(
            'Trusted status restored for ${user.name ?? user.email ?? "user"}.');
        return true;
      } else {
        await _dialogService.showApiError(res.data);
      }
    } catch (e, s) {
      _globalService.logError(
          "Error restoring trusted status", e.toString(), s);
    } finally {
      loading(false);
    }
    return false;
  }

  Future<void> getUsers() async {
    try {
      loading(true);
      var usersRes = await _apiService.getUsers();

      if (usersRes.errorCode == "PA0004") {
        users = (usersRes.data as List)
            .map((json) => User.fromJson(json as Map<String, dynamic>))
            .toList();
        _applyFilters(notify: false);
      } else {
        await _dialogService.showApiError(usersRes.data);
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occured When Renew User Token", e.toString(), s);
    } finally {
      notifyListeners();
      loading(false);
    }
  }

  void filterUsers(String pattern) {
    _searchPattern = pattern;
    _applyFilters();
  }

  void setRoleFilter(String role) {
    selectedRoleFilter = role;
    _applyFilters();
  }

  void resetFilter() {
    _searchPattern = '';
    _applyFilters();
  }

  void _applyFilters({bool notify = true}) {
    if (users == null) {
      filteredUsers = null;
      if (notify) notifyListeners();
      return;
    }

    final query = _searchPattern.trim().toLowerCase();
    final roleTarget = selectedRoleFilter.trim().toLowerCase();

    filteredUsers = users!.where((u) {
      final matchesSearch = query.isEmpty ||
          (u.email ?? "N/A").toLowerCase().contains(query);
      final matchesRole = roleTarget == 'all' ||
          (u.role ?? '').trim().toLowerCase() == roleTarget;
      return matchesSearch && matchesRole;
    }).toList();

    if (notify) notifyListeners();
  }

  IconData getRoleIcon(String role) {
    switch (role.toLowerCase()) {
      case 'admin':
        return Icons.security;
      case 'adopter':
        return Icons.favorite;
      case 'donor':
        return Icons.volunteer_activism;
      case 'ngo':
        return Icons.business_rounded;
      default:
        return Icons.help_outline;
    }
  }

  void gotoEditUser(User user) async {
    path = null;
    await _navigationService.pushModalBottom(Routes.user_edit_modal,
        data: UserEditModal(user: user));
  }

  Future<void> deleteUser(String userId) async {
    try {
      loading(true, loadingText: "Deleting User");
      bool res = await _dialogService.showAlertDialog(
          Message(description: "Do you Really want to delete User ?"));
      if (res) {
        var resDelete =
            await _apiService.deleteUser(SingleUser(userId: userId));
        if (resDelete.errorCode == "PA0004") {
          _dialogService.showSuccess(text: "User Deleted Sucess Fully");
        } else {
          await _dialogService.showApiError(resDelete.data);
        }
      }
    } catch (e) {
      loading(false);
      debugPrint("Error => $e");
    } finally {
      loading(false);
    }
  }

  void updateUser(String email, String number, User user) async {
    try {
      loading(true);
      var updateUserRes = await _apiService.updateUser(User(
          userId: user.userId,
          email: email,
          phoneNumber: number,
          role: role,
          deviceId: user.deviceId,
          password: user.password));

      if (updateUserRes.errorCode == "PA0004") {
        debugPrint("User Updated Success Fully");
        loading(false);
        if (path != null) {
          _updateImage(user.userId, path!);
        }
      } else {
        await _dialogService.showApiError(updateUserRes.data);
      }
    } catch (e) {
      loading(false);
      debugPrint(e.toString());
    } finally {
      loading(false);
    }
  }

  void _updateImage(String userId, String path) async {
    try {
      loading(true, loadingText: "Uploading Image");
      var imageRes = await _apiService.uploadProfileImage(path, userId);
      if (imageRes.errorCode == "PA0000") {
        debugPrint("User Updated Success Fully");
      } else {
        await _dialogService
            .showAlert(Message(description: "Failed To update Image"));
      }
    } catch (e) {
      loading(false);
      debugPrint(e.toString());
    } finally {
      loading(false);
    }
  }

  UserProfile? userProfile;
  bool isCheckingLinks = false;
  String? linkCheckError;

  Future<void> showLink(String userId,
      {bool isAdmin = false, String role = "Adopter"}) async {
    User? user;
    if (users != null) {
      for (final candidate in users!) {
        if (candidate.userId == userId) {
          user = candidate;
          break;
        }
      }
    }

    if (user == null) {
      try {
        loading(true, loadingText: "Checking Links");
        final userRes = await _apiService
            .userInfoById(SingleUser(userId: userId))
            .timeout(const Duration(seconds: 8));
        if (userRes.errorCode == "PA0004") {
          user = userRes.dataAs(User.fromJson);
        }
      } catch (e) {
        debugPrint("showLink userInfoById error: $e");
      } finally {
        loading(false);
      }
    }

    if (user == null) return;

    userProfile = null;
    pets = null;
    linkCheckError = null;
    isCheckingLinks = true;
    notifyListeners();

    // Load linked profile & pets asynchronously with an 8s timeout so the
    // modal opens immediately without a blocking overlay.
    _loadLinkedRecords(userId, isAdmin: isAdmin, role: role);

    await _navigationService.pushModalBottom(
      Routes.user_link_modal,
      data: UserLinkModal(
        user: user,
        pets: pets,
        userProfile: userProfile,
      ),
    );
  }

  Future<void> _loadLinkedRecords(
    String userId, {
    required bool isAdmin,
    required String role,
  }) async {
    try {
      final profileRes = await _apiService
          .getProfile(SingleUser(userId: userId))
          .timeout(const Duration(seconds: 8));

      if (profileRes.errorCode == "PA0004") {
        userProfile = profileRes.dataAs(UserProfile.fromJson);
        if (role.toLowerCase() == "donor" || isAdmin) {
          await _getpetuserId(userId);
        }
      }
    } catch (e) {
      linkCheckError = e.toString();
      debugPrint("showLink _loadLinkedRecords error: $e");
    } finally {
      isCheckingLinks = false;
      notifyListeners();
    }
  }

  List<PetResponse>? pets;
  Future<void> _getpetuserId(String userId) async {
    try {
      final petRes = await _apiService
          .getPetByUserId(SingleUser(userId: userId))
          .timeout(const Duration(seconds: 8));

      if (petRes.errorCode == "PA0004" && petRes.data is List) {
        pets = (petRes.data as List)
            .map((json) => PetResponse.fromJson(json as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint("showLink _getpetuserId error: $e");
    }
  }

  void gotoPrevious() async {
    await _navigationService.pushNamedAndRemoveUntil(Routes.admin,
        args: TransitionType.slideLeft);
  }
}

