import 'dart:convert';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/meetup_verification.dart';
import 'package:petadoption/models/response_models/user_verification.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/http_service.dart';
import 'package:petadoption/viewModel/base_view_model.dart';

import '../services/dialog_service.dart';
import '../services/navigation_service.dart';

NavigationService get navigationService => locator<NavigationService>();
IDialogService get dialogService => locator<IDialogService>();

class UserVerificationViewModel extends BaseViewModel {
  IAPIService get _apiService => locator<IAPIService>();
  GlobalService get _globalService => locator<GlobalService>();

  List<UserVerification>? verifications;
  UserVerification? own;
  String? cnicpath, cnicBackPath, billImage, error;
  bool submitting = false, loadingOwn = false;
  Future<void> getApplications() async {
    final res = await _apiService.getUserVerifications();
    if (res.errorCode == 'PA0004') {
      verifications = (res.data as List)
          .map((v) => UserVerification.fromJson(v as Map<String, dynamic>))
          .toList();
    }
    notifyListeners();
  }

  Future<void> loadOwn([String? explicitUserId]) async {
    own = null;
    cnicpath = null;
    cnicBackPath = null;
    billImage = null;
    error = null;
    loadingOwn = true;
    notifyListeners();
    try {
      final id = explicitUserId ?? _globalService.getuser()?.userId;
      if (id == null) throw StateError('Sign in to submit your identity.');
      final res = await _apiService
          .getUserVerificationByUserId(UserVerification(userId: id));
      if (res.errorCode == 'PA0004') {
        own = res.dataAs(UserVerification.fromJson);
      } else if (res.statusCode != 404) {
        throw StateError('Could not load your verification. Please retry.');
      }
    } catch (e) {
      error = e.toString().replaceFirst('Bad state: ', '');
    } finally {
      loadingOwn = false;
      notifyListeners();
    }
  }

  void resetCnicPath() {
    cnicpath = null;
    notifyListeners();
  }

  void resetBillImagePath() {
    billImage = null;
    notifyListeners();
  }

  Future<bool> addUserVerification(
      Meetup? meet, UserVerification verification,
      [String? explicitUserId]) async {
    if (submitting) return false;
    error = null;
    submitting = true;
    notifyListeners();
    try {
      final actor = _globalService.getuser();
      final effectiveUserId = explicitUserId ?? actor?.userId;
      if (effectiveUserId == null) throw StateError('Sign in first.');
      if ((verification.address ?? '').trim().length < 5) {
        throw StateError('Enter your full address.');
      }
      if (cnicpath == null && own?.cnicPic == null ||
          cnicBackPath == null && own?.cnicBackPic == null) {
        throw StateError('Upload both front and back of your CNIC.');
      }
      var res = await _apiService.addUserVerification(UserVerification(
          userId: effectiveUserId,
          address: verification.address,
          cnicNumber: verification.cnicNumber,
          isRescuer: verification.isRescuer,
          organizationName: verification.organizationName));
      if (res.errorCode != 'PA0004') {
        throw StateError('Could not save your address. Please retry.');
      }
      var saved = res.dataAs(UserVerification.fromJson);
      for (final entry in [
        MapEntry('front', cnicpath),
        MapEntry('back', cnicBackPath),
        MapEntry('bill', billImage)
      ]) {
        if (entry.value == null) continue;
        final upload = entry.key == 'front'
            ? await _apiService.uploadCnicImage(entry.value!, effectiveUserId)
            : entry.key == 'back'
                ? await _apiService.uploadCnicBackImage(
                    entry.value!, effectiveUserId)
                : await _apiService.uploadBillImage(
                    entry.value!, effectiveUserId);
        if (upload.errorCode != 'PA0004') {
          throw StateError(
              'Could not upload ${entry.key} image. Your saved data is retained; retry submission.');
        }
        saved = upload.dataAs(UserVerification.fromJson);
      }
      // Personal donor verification must never be linked as the adopter's identity.
      if (actor?.role?.toLowerCase() == 'adopter' &&
          meet?.adopterId == effectiveUserId &&
          meet?.meetupId != null) {
        final created = await _apiService.addMeetupVerification(
            MeetupVerification(meetupId: meet!.meetupId));
        if (created.errorCode != 'PA0004') {
          throw StateError(
              'Identity saved, but could not prepare meetup verification. Retry to link it.');
        }
        final linked = await _apiService.updateMeetupVerification(
            MeetupVerification(
                meetupId: meet.meetupId, verificationId: saved.verificationId));
        if (linked.errorCode != 'PA0004') {
          throw StateError(
              'Identity saved, but could not link it to this meetup. Retry.');
        }
      }
      own = (saved.verificationStatus != null &&
              saved.verificationStatus!.trim().isNotEmpty)
          ? saved
          : saved.copyWithModel(UserVerification(verificationStatus: 'Pending'));
      cnicpath = null;
      cnicBackPath = null;
      billImage = null;
      return true;
    } catch (e) {
      error = e.toString().replaceFirst('Bad state: ', '');
      return false;
    } finally {
      submitting = false;
      notifyListeners();
    }
  }

  Future<bool> reviewVerification(
      String verificationId, bool approved, String? reason,
      [String? explicitUserId]) async {
    submitting = true;
    error = null;
    notifyListeners();
    try {
      final res = await locator<HttpService>()
          .putData('api/user-verifications/$verificationId', {
        'verification_status': approved ? 'Approved' : 'Rejected',
        'rejection_reason': reason ?? '',
      });
      final body = jsonDecode(res.body);
      if (body['success'] != true) {
        throw StateError(body['message'] ?? 'Review failed');
      }
      await loadOwn(explicitUserId);
      return true;
    } catch (e) {
      error = e.toString().replaceFirst('Bad state: ', '');
      return false;
    } finally {
      submitting = false;
      notifyListeners();
    }
  }
}
