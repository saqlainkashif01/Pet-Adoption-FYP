import 'package:flutter/material.dart';
import 'package:petadoption/helpers/error_handler.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/request_models/application_model.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/meetup_verification.dart';
import 'package:petadoption/models/response_models/payment.dart';
import 'package:petadoption/models/response_models/user_verification.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/admin_view_models/user_admin_view_model.dart';
import 'package:petadoption/viewModel/base_view_model.dart';

NavigationService get navigationService => locator<NavigationService>();

class MeetupVerificationViewModel extends BaseViewModel {
  UserAdminViewModel get _userModel => locator<UserAdminViewModel>();
  IAPIService get _apiService => locator<IAPIService>();
  IDialogService get _dialogService => locator<IDialogService>();
  GlobalService get _globalService => locator<GlobalService>();
  List<MeetupVerification>? verifymeetups;
  List<MeetupVerification>? fiteredMeetups;

  String? verificationStatusFilter;
  String searchQuery = "";

  bool isAdmin() {
    return _globalService.getuser()?.role.toString().toLowerCase() == "admin";
  }

  void showLink(String userId) {
    _userModel.showLink(userId, isAdmin: isAdmin());
  }

  Future<ApplicationModel?> getApplicationInfo(String applicationId) async {
    try {
      var res = await _apiService.getUserApplicationBYId(
          ApplicationModel(applicationId: applicationId));
      if (res.errorCode == "PA0004") {
        return await res.dataAs(ApplicationModel.fromJson);
      }
      return null;
    } catch (e, s) {
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
      return null;
    }
  }

  Future<Payment?> getPaymentInfo(String paymentId) async {
    try {
      var res = await _apiService
          .getUserPaymentByPaymentId(Payment(paymentId: paymentId));
      if (res.errorCode == "PA0004") {
        return await res.dataAs(Payment.fromJson);
      }
      return null;
    } catch (e, s) {
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
      return null;
    }
  }

  Future<UserVerification?> getUserVerificationBYId(
      String verificationId) async {
    try {
      var res = await _apiService.getUserVerificationById(
          UserVerification(verificationId: verificationId));
      if (res.errorCode == "PA0004") {
        return await res.dataAs(UserVerification.fromJson);
      }
      return null;
    } catch (e, s) {
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
      return null;
    }
  }

  String? userVerificationStatusFilter;
  String? applicationVerificationStatusFilter;

  void setUserVerificationStatusFilter(String? value) {
    userVerificationStatusFilter = value;
    _applyFilters();
  }

  void setApplicationVerificationStatusFilter(String? value) {
    applicationVerificationStatusFilter = value;
    _applyFilters();
  }

  Future<void> getMeetupVerifications() async {
    try {
      loading(true);
      var verRes = await _apiService.getMeetupVerifications();

      if (verRes.errorCode == "PA0004") {
        verifymeetups = (verRes.data as List)
            .map((json) =>
                MeetupVerification.fromJson(json as Map<String, dynamic>))
            .toList();

        // Sort by numeric meetupId ascending if available to ensure deterministic, clean sequential numbering
        verifymeetups!.sort((a, b) {
          final idA = int.tryParse(a.meetupId ?? '');
          final idB = int.tryParse(b.meetupId ?? '');
          if (idA != null && idB != null) return idA.compareTo(idB);
          return (a.meetupId ?? '').compareTo(b.meetupId ?? '');
        });

        // Assign clean 1-based sequential display IDs (Meetup #1, #2... and Application #1, #2...)
        for (int i = 0; i < verifymeetups!.length; i++) {
          verifymeetups![i].displayMeetupNumber = i + 1;
          verifymeetups![i].displayApplicationNumber = i + 1;
        }

        // Cache user emails for search matching
        final Map<String, String> userEmailMap = {};
        try {
          if (_userModel.users == null || _userModel.users!.isEmpty) {
            await _userModel.getUsers();
          }
          if (_userModel.users != null) {
            for (var u in _userModel.users!) {
              if (u.email != null) {
                userEmailMap[u.userId.toString()] = u.email!;
              }
            }
          }
        } catch (_) {}

        for (var a in verifymeetups!) {
          debugPrint(a.toJson().toString());
          if (a.applicationId != null && a.applicationId!.isNotEmpty) {
            var res = await getApplicationInfo(a.applicationId ?? "");
            a.application = res;
          }
          if (a.paymentId != null && a.paymentId!.isNotEmpty) {
            var res = await getPaymentInfo(a.paymentId ?? "");
            a.paymentInfo = res;
          }
          if (a.paymentInfo == null && a.paymentAmount != null && a.paymentAmount! > 0) {
            a.paymentInfo = Payment(
              paymentId: a.paymentId ?? "1",
              amount: a.paymentAmount,
              meetupId: a.meetupId,
            );
          }
          if (a.verificationId != null && a.verificationId!.isNotEmpty) {
            var res = await getUserVerificationBYId(a.verificationId ?? "");
            a.userVerification = res;
          }

          final targetUserId = a.userVerification?.userId ?? a.application?.userId;
          if (targetUserId != null && userEmailMap.containsKey(targetUserId.toString())) {
            a.userEmail = userEmailMap[targetUserId.toString()];
          }
          if (a.userEmail == null && a.application?.user?.email != null) {
            a.userEmail = a.application!.user!.email;
          }
        }

        _applyFilters();
      } else {
        await _dialogService.showApiError(verRes.data);
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occured When Fetching Applications", e.toString(), s);
    } finally {
      loading(false);
    }
  }

  String? paymentStatusFilter;

  void setVerificationStatusFilter(String? value) {
    verificationStatusFilter = value;
    _applyFilters();
  }

  void setPaymentStatusFilter(String? value) {
    paymentStatusFilter = value;
    _applyFilters();
  }

  void setSearchQuery(String value) {
    searchQuery = value.toLowerCase();
    _applyFilters();
  }

  void _applyFilters() {
    if (verifymeetups == null) {
      fiteredMeetups = null;
      notifyListeners();
      return;
    }

    final q = searchQuery.trim().toLowerCase();
    final numMatch = RegExp(r'\d+').stringMatch(q);

    fiteredMeetups = verifymeetups!.where((meetup) {
      final adminStatus = (meetup.adminVerificationStatus ??
              meetup.adopterVerificationStatus ??
              "")
          .trim()
          .toLowerCase();
      final meetsVerification = verificationStatusFilter == null ||
          adminStatus == verificationStatusFilter;

      final meetsPayment = paymentStatusFilter == null ||
          (meetup.paymentStatus?.toLowerCase() == paymentStatusFilter);

      final rawUserStatus = (meetup.userVerificationStatus ??
              meetup.userVerification?.verificationStatus ??
              meetup.adopterVerificationStatus ??
              "")
          .trim()
          .toLowerCase();
      final userVerificationStatus =
          (rawUserStatus == "approved" ||
                  rawUserStatus == "done" ||
                  rawUserStatus == "verified")
              ? "done"
              : (rawUserStatus == "pending"
                  ? "pending"
                  : (rawUserStatus == "rejected" ? "rejected" : "not done"));
      final meetsUserVerification = userVerificationStatusFilter == null ||
          userVerificationStatus == userVerificationStatusFilter ||
          (userVerificationStatusFilter == "not done" &&
              userVerificationStatus != "done");

      final applicationVerificationStatus = (meetup.applicationStatus ??
              meetup.application?.verificationStatus ??
              "pending")
          .trim()
          .toLowerCase();
      final meetsApplicationVerification =
          applicationVerificationStatusFilter == null ||
              applicationVerificationStatus ==
                  applicationVerificationStatusFilter;

      final meetsDisplayMeetup = meetup.displayMeetupNumber != null &&
          (meetup.displayMeetupNumber.toString() == q ||
              "#${meetup.displayMeetupNumber}" == q ||
              "meetup #${meetup.displayMeetupNumber}".toLowerCase().contains(q) ||
              "meetup ${meetup.displayMeetupNumber}".toLowerCase().contains(q) ||
              (numMatch != null && meetup.displayMeetupNumber.toString() == numMatch));

      final meetsDisplayApp = meetup.displayApplicationNumber != null &&
          (meetup.displayApplicationNumber.toString() == q ||
              "#${meetup.displayApplicationNumber}" == q ||
              "application #${meetup.displayApplicationNumber}".toLowerCase().contains(q) ||
              "application ${meetup.displayApplicationNumber}".toLowerCase().contains(q) ||
              (numMatch != null && meetup.displayApplicationNumber.toString() == numMatch));

      final meetsUnderlyingId =
          (meetup.meetupId?.toLowerCase().contains(q) ?? false) ||
          (meetup.applicationId?.toLowerCase().contains(q) ?? false) ||
          (meetup.verificationId?.toLowerCase().contains(q) ?? false) ||
          (meetup.paymentId?.toLowerCase().contains(q) ?? false);

      final meetsUser =
          (meetup.userEmail?.toLowerCase().contains(q) ?? false) ||
          (meetup.adopterEmail?.toLowerCase().contains(q) ?? false) ||
          (meetup.donorEmail?.toLowerCase().contains(q) ?? false) ||
          (meetup.adopterName?.toLowerCase().contains(q) ?? false) ||
          (meetup.donorName?.toLowerCase().contains(q) ?? false) ||
          (meetup.petName?.toLowerCase().contains(q) ?? false) ||
          (meetup.userVerification?.userId
                  .toString()
                  .toLowerCase()
                  .contains(q) ??
              false) ||
          (meetup.application?.userId?.toLowerCase().contains(q) ?? false);

      final meetsSearch = q.isEmpty ||
          meetsDisplayMeetup ||
          meetsDisplayApp ||
          meetsUnderlyingId ||
          meetsUser;

      return meetsVerification &&
          meetsPayment &&
          meetsUserVerification &&
          meetsApplicationVerification &&
          meetsSearch;
    }).toList();

    fiteredMeetups!.sort((a, b) =>
        (a.displayMeetupNumber ?? 0).compareTo(b.displayMeetupNumber ?? 0));

    notifyListeners();
  }

  void gotoMeetupVerificationDetails(MeetupVerification meetup) {
    navigationService.pushNamed(Routes.adminmeetupverification,
        data: meetup, args: TransitionType.slideBottom);
  }

  Future<({bool success, String message})> updateMeetupVerification(
      MeetupVerification meetup) async {
    try {
      loading(true, loadingText: "Updating verification status...");
      final res = await _apiService.updateMeetupVerification(meetup);
      if (res.errorCode == "PA0004") {
        String msg = "Meetup verification status updated.";
        if (res.data is Map && res.data['message'] != null) {
          msg = res.data['message'].toString();
        }
        await getMeetupVerifications();
        return (success: true, message: msg);
      }
      String errMsg = "Failed to update verification status.";
      if (res.data is Map && res.data['message'] != null) {
        errMsg = res.data['message'].toString();
      } else if (res.data is String && res.data.toString().isNotEmpty) {
        errMsg = res.data.toString();
      } else if (res.error != null && res.error!.isNotEmpty) {
        errMsg = res.error!;
      }
      return (success: false, message: errMsg);
    } catch (e) {
      return (success: false, message: "Error updating verification: $e");
    } finally {
      loading(false);
    }
  }

  Future<void> gotoUserVerificationpage(
      String userId, UserVerification? userverification) async {
    try {
      loading(true);
      var res = await _apiService.getMeetupsByUserId(Meetup(userId: userId));
      if (res.errorCode == "PA0004") {
        meets = (res.data as List)
            .map((json) => Meetup.fromJson(json as Map<String, dynamic>))
            .toList();
      }
      if (meets != null && meets!.isNotEmpty) {
        meets!.first.userVerification = userverification;
        // meets!.first.application = application;
        navigationService.pushNamed(Routes.userverification,
            data: meets!.first, args: TransitionType.slideBottom);
      } else {
        final fallback = Meetup(userId: userId, adopterId: userId)
          ..userVerification = userverification;
        navigationService.pushNamed(Routes.userverification,
            data: fallback, args: TransitionType.slideBottom);
      }
    } catch (e, s) {
      printError(error: e.toString(), stack: s.toString(), tag: tag);
    } finally {
      loading(false);
    }
  }

  String tag = "Application ViewModel";
  List<Meetup>? meets;
  Future<void> gotoApplicatiopage(
      String userId, ApplicationModel application) async {
    try {
      loading(true);
      var res = await _apiService.getMeetupsByUserId(Meetup(userId: userId));
      if (res.errorCode == "PA0004") {
        meets = (res.data as List)
            .map((json) => Meetup.fromJson(json as Map<String, dynamic>))
            .toList();
      }
      if (meets != null) {
        meets!.first.application = application;
        navigationService.pushNamed(Routes.application,
            data: meets!.first, args: TransitionType.slideTop);
      }
    } catch (e, s) {
      printError(error: e.toString(), stack: s.toString(), tag: tag);
    } finally {
      loading(false);
    }
  }

  void userInfo(String id) async {
    _userModel.showLink(id, isAdmin: true);
  }

  Future<void> updateApplication(ApplicationModel application) async {
    try {
      loading(true, loadingText: "Submitting Application");
      var addApp = await _apiService.updateApplication(application);
      if (addApp.errorCode == "PA0004") {
        _dialogService.showGlassyErrorDialog("Application Sent Successfully");
      } else {
        await _dialogService.showApiError(addApp.data);
        loading(false);
      }
    } catch (e) {
      loading(false);
    } finally {
      loading(false);
    }
  }
}
