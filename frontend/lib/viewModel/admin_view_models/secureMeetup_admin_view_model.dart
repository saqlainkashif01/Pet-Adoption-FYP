// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:petadoption/custom_widgets/os_map_picker.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/helpers/current_location.dart';
// ignore: unused_import
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/message.dart';
import 'package:petadoption/models/request_models/application_model.dart';
import 'package:petadoption/models/request_models/proof_image.dart';
import 'package:petadoption/models/request_models/receiver_model.dart';
import 'package:petadoption/models/request_models/single_pet.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/payment.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/helpers/date_formatter.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import 'package:petadoption/viewModel/home_view_model.dart';
import 'package:petadoption/viewModel/profile_view_model.dart';
import 'package:petadoption/views/modals/admin_modals/meetup_edit_modal.dart';
import 'package:petadoption/views/modals/admin_modals/secure_edit_modal.dart';

import '../../models/error_models/error_reponse.dart';
import '../../models/request_models/delete_user.dart';
import '../../models/response_models/meetup_verification.dart';
import '../../models/response_models/pet_response.dart';
import '../../models/response_models/secure_meetup.dart';
import '../../views/modals/admin_modals/pet_edit_modal.dart';
import '../../views/modals/payment_modal.dart';
import 'user_admin_view_model.dart';

class SecureMeetupAdminViewModel extends BaseViewModel {
  NavigationService get _navigationService => locator<NavigationService>();
  IDialogService get _dialogService => locator<IDialogService>();
  IAPIService get _apiService => locator<IAPIService>();
  GlobalService get _globalService => locator<GlobalService>();
  UserAdminViewModel get _userModel => locator<UserAdminViewModel>();
  String? proofPicPath;
  String? adopterIdPath;
  String? adopterIdBackPath;
  List<SecureMeetup>? secureMeetups;
  List<SecureMeetup>? filteredSecure;
  bool isAdmin() {
    return _globalService.getuser()?.role.toString().toLowerCase() == "admin";
  }

  bool isActive = false;

  void setisActive(bool isActive) {
    this.isActive = isActive;
    notifyListeners();
  }

  Color getColor(String approval) {
    switch (approval.toLowerCase()) {
      case 'pending':
        {
          return Colors.grey;
        }

      case 'valid' || 'approved' || 'applied':
        {
          return Colors.green;
        }

      case 'invalid' || 'rejected':
        {
          return Colors.red;
        }

      default:
        return Colors.grey;
    }
  }

  Future<void> getSecureMeetups() async {
    try {
      loading(true);
      var secureRes = await _apiService.getSecureMeetups();

      if (secureRes.errorCode == "PA0004") {
        secureMeetups = (secureRes.data as List)
            .map((json) => SecureMeetup.fromJson(json as Map<String, dynamic>))
            .toList();
        filteredSecure = List.from(secureMeetups!);
      } else {
        await _dialogService.showApiError(secureRes.data);
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occured When Renew User Token", e.toString(), s);
    } finally {
      notifyListeners();
      loading(false);
    }
  }

  void filterSecureMeetup(String pattern) {
    if (pattern.trim().isEmpty) {
      filteredSecure = List.from(secureMeetups ?? []);
    } else {
      filteredSecure = secureMeetups
          ?.where((u) =>
              u.currentAddress!.toLowerCase().contains(pattern.toLowerCase()))
          .toList();
    }
    notifyListeners();
  }

  void resetFilter() {
    filteredSecure = List.from(secureMeetups ?? []);
    notifyListeners();
  }

  Future<void> deleteSecureMeetup(String secureId) async {
    try {
      loading(true, loadingText: "Deleting SecureMeetup");
      bool res = await _dialogService.showAlertDialog(
          Message(description: "Do you Really want to delete SecureMeetup ?"));
      if (res) {
        var resDelete = await _apiService
            .deleteSecureMeetup(SecureMeetup(secureMeetupId: secureId));
        if (resDelete.errorCode == "PA0004") {
          debugPrint("SecureMeetup Deleted Sucess Fully");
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

  Future<bool> updateSecureMeetup(String phoneNumber, String currentAddress,
      String rejectionReason, SecureMeetup secure) async {
    try {
      await setBusy(true);
      await loading(true, loadingText: "Saving Secure Meetup details...");

      meetup?.currentAddress = currentAddress;
      meetup?.phoneNumber = phoneNumber;

      final meetupId = secure.meetupId ?? meetup?.meetupId;
      if (meetupId == null || meetupId.isEmpty) {
        await loading(false);
        await setBusy(false);
        await _dialogService.showApiError("Meetup ID is missing.");
        return false;
      }

      // 1. If user picked new images, upload them first
      final bool hasNewImages = (proofPicPath != null && proofPicPath!.isNotEmpty) ||
          (adopterIdPath != null && adopterIdPath!.isNotEmpty) ||
          (adopterIdBackPath != null && adopterIdBackPath!.isNotEmpty);

      if (hasNewImages) {
        final imgRes = await _apiService.uploadSecureMeetupImages(ProofImages(
          meetupId: meetupId,
          proofPicPath: proofPicPath,
          adopterIdFrontPath: adopterIdPath,
          adopterIdBackPath: adopterIdBackPath,
        ));
        if (imgRes.errorCode != "PA0004") {
          await loading(false);
          await setBusy(false);
          final errorMsg = (imgRes.data is Map && imgRes.data['message'] != null)
              ? imgRes.data['message'].toString()
              : (imgRes.error ?? "Failed to upload meetup proof images.");
          await _dialogService.showApiError(errorMsg);
          return false;
        }

        if (imgRes.data is Map<String, dynamic>) {
          final uploadedData = SecureMeetup.fromJson(imgRes.data as Map<String, dynamic>);
          if (uploadedData.proofPicUrl != null) meetup?.proofPicUrl = uploadedData.proofPicUrl;
          if (uploadedData.adopterIdFrontUrl != null) meetup?.adopterIdFrontUrl = uploadedData.adopterIdFrontUrl;
          if (uploadedData.adopterIdBackUrl != null) meetup?.adopterIdBackUrl = uploadedData.adopterIdBackUrl;
          if (uploadedData.secureMeetupId != null) secure.secureMeetupId = uploadedData.secureMeetupId;
        }
        proofPicPath = null;
        adopterIdPath = null;
        adopterIdBackPath = null;
      }

      // 2. Update / save text fields
      final updateRes = await _apiService.updateSecureMeetup(SecureMeetup(
        secureMeetupId: secure.secureMeetupId,
        meetupId: meetupId,
        phoneNumber: phoneNumber,
        currentAddress: currentAddress,
        location: currentAddress,
        latitude: secure.latitude ?? meetup?.latitude,
        longitude: secure.longitude ?? meetup?.longitude,
        rejectionReason: rejectionReason,
        approval: meetup?.approval ?? "Pending",
      ));

      if (updateRes.errorCode != "PA0004") {
        await loading(false);
        await setBusy(false);
        final errorMsg = (updateRes.data is Map && updateRes.data['message'] != null)
            ? updateRes.data['message'].toString()
            : (updateRes.error ?? "Failed to save secure meetup details.");
        await _dialogService.showApiError(errorMsg);
        return false;
      }

      bool isAdoptionCompleted = false;
      bool isHandoverCompleted = false;
      bool isAwaitingAdmin = false;
      if (updateRes.data is Map<String, dynamic>) {
        final map = updateRes.data as Map<String, dynamic>;
        if (map['adoption_completed'] == true) {
          isAdoptionCompleted = true;
        }
        if (map['handover_completed'] == true) {
          isHandoverCompleted = true;
        }
        if (map['awaiting_admin'] == true) {
          isAwaitingAdmin = true;
        }
        final savedData = SecureMeetup.fromJson(map);
        if (savedData.secureMeetupId != null) secure.secureMeetupId = savedData.secureMeetupId;
        if (savedData.approval != null) meetup?.approval = savedData.approval;
      }

      meetup?.currentAddress = currentAddress;
      meetup?.phoneNumber = phoneNumber;
      if (rejectionReason.isNotEmpty) meetup?.rejectionReason = rejectionReason;

      try {
        await getSecureMeetups();
      } catch (e) {
        debugPrint("Error refreshing secure meetups: $e");
      }
      try {
        await locator<ProfileViewModel>().getMeetupByUserId();
      } catch (e) {
        debugPrint("Error refreshing profile: $e");
      }
      try {
        if (locator.isRegistered<HomeViewModel>()) {
          await locator<HomeViewModel>().getPets();
        }
      } catch (e) {
        debugPrint("Error refreshing home: $e");
      }

      await loading(false);
      await setBusy(false);
      final successMsg = isAdoptionCompleted
          ? "Handover completed! Adoption finalized."
          : (isHandoverCompleted || isAwaitingAdmin)
              ? "Handover verification submitted! Waiting for Admin Verification to finalize adoption."
              : "Secure meetup details submitted successfully.";
      await _dialogService.showSuccess(text: successMsg);
      return true;
    } catch (e) {
      await loading(false);
      await setBusy(false);
      debugPrint("updateSecureMeetup error: $e");
      final errorMsg = e.toString().replaceAll("Exception:", "").trim();
      await _dialogService.showApiError(
          errorMsg.isNotEmpty ? errorMsg : "Network or server failure occurred.");
      return false;
    }
  }

  Future<bool> confirmHandover({
    required SecureMeetup secure,
    required String currentAddress,
    String? phoneNumber,
    String? latitudeStr,
    String? longitudeStr,
    String? roleOverride,
  }) async {
    try {
      await setBusy(true);
      await loading(true, loadingText: "Confirming handover...");

      final meetupId = secure.meetupId ?? meetup?.meetupId;
      if (meetupId == null || meetupId.isEmpty) {
        await loading(false);
        await setBusy(false);
        await _dialogService.showApiError("Meetup ID is missing.");
        return false;
      }

      if (proofPicPath != null && proofPicPath!.isNotEmpty) {
        final imgRes = await _apiService.uploadSecureMeetupImages(ProofImages(
          meetupId: meetupId,
          proofPicPath: proofPicPath,
        ));
        if (imgRes.errorCode != "PA0004") {
          await loading(false);
          await setBusy(false);
          final errorMsg = (imgRes.data is Map && imgRes.data['message'] != null)
              ? imgRes.data['message'].toString()
              : (imgRes.error ?? "Failed to upload proof picture.");
          await _dialogService.showApiError(errorMsg);
          return false;
        }
        if (imgRes.data is Map<String, dynamic>) {
          final uploaded =
              SecureMeetup.fromJson(imgRes.data as Map<String, dynamic>);
          meetup?.proofPicUrl = uploaded.proofPicUrl ?? meetup?.proofPicUrl;
          secure.proofPicUrl = uploaded.proofPicUrl ?? secure.proofPicUrl;
          if (uploaded.secureMeetupId != null) {
            secure.secureMeetupId = uploaded.secureMeetupId;
            meetup?.secureMeetupId = uploaded.secureMeetupId;
          }
        }
        proofPicPath = null;
      }

      final payload = <String, dynamic>{
        'meetup_id': meetupId,
        if (currentAddress.trim().isNotEmpty)
          'current_address': currentAddress.trim(),
        if (phoneNumber != null && phoneNumber.trim().isNotEmpty)
          'phone_number': phoneNumber.trim(),
        if (latitudeStr != null && latitudeStr.trim().isNotEmpty)
          'latitude': latitudeStr.trim(),
        if (longitudeStr != null && longitudeStr.trim().isNotEmpty)
          'longitude': longitudeStr.trim(),
        if (roleOverride != null && roleOverride.isNotEmpty)
          'role': roleOverride,
      };

      final res = await _apiService.confirmSecureMeetup(payload);
      if (res.errorCode != "PA0004") {
        await loading(false);
        await setBusy(false);
        final errorMsg = (res.data is Map && res.data['message'] != null)
            ? res.data['message'].toString()
            : (res.error ?? "Failed to confirm handover.");
        await _dialogService.showApiError(errorMsg);
        return false;
      }

      String msg = "Handover updated!";
      if (res.data is Map<String, dynamic>) {
        final map = res.data as Map<String, dynamic>;
        final updated = SecureMeetup.fromJson(map);
        meetup?.donorConfirmed = updated.donorConfirmed;
        meetup?.adopterConfirmed = updated.adopterConfirmed;
        meetup?.approval = updated.approval ?? meetup?.approval;
        meetup?.proofPicUrl = updated.proofPicUrl ?? meetup?.proofPicUrl;
        meetup?.currentAddress =
            updated.currentAddress ?? currentAddress.trim();
        meetup?.latitude = updated.latitude ?? latitudeStr;
        meetup?.longitude = updated.longitude ?? longitudeStr;
        secure.donorConfirmed = updated.donorConfirmed;
        secure.adopterConfirmed = updated.adopterConfirmed;
        secure.approval = updated.approval ?? secure.approval;
        if (updated.secureMeetupId != null) {
          secure.secureMeetupId = updated.secureMeetupId;
        }
        final isAdoptionCompleted = map['adoption_completed'] == true ||
            (updated.donorConfirmed && updated.adopterConfirmed);
        if (isAdoptionCompleted) {
          meetup?.approval = 'Approved';
          secure.approval = 'Approved';
          meetup?.meetupinfo?.status = 'completed';
          meetup?.meetupinfo?.petStatus = 'Adopted';
          meetup?.meetupinfo?.petIsAdopted = true;
          msg = 'Secure Meetup completed! Pet marked as Adopted.';
        } else if (map['message'] != null) {
          msg = map['message'].toString();
        }
      }

      try {
        await locator<ProfileViewModel>().getMeetupByUserId();
      } catch (_) {}
      try {
        if (locator.isRegistered<HomeViewModel>()) {
          await locator<HomeViewModel>().getPets();
        }
      } catch (_) {}

      await loading(false);
      await setBusy(false);
      notifyListeners();
      await _dialogService.showSuccess(text: msg);
      return true;
    } catch (e) {
      await loading(false);
      await setBusy(false);
      await _dialogService.showApiError(
          e.toString().replaceAll("Exception:", "").trim());
      return false;
    }
  }

  void gotoPrevious() async {
    await _navigationService.pushNamedAndRemoveUntil(Routes.admin,
        args: TransitionType.slideLeft);
  }

  SecureMeetup? meetup;

  bool isEdit = false;
  void setSecureMeetup(SecureMeetup meetup) {
    this.meetup = meetup;
  }

  void setEdit() {
    isEdit = !isEdit;
    notifyListeners();
  }

  Future<dynamic> gotoEditSecure(SecureMeetup meetup) async {
    try {
      isEdit = true;
      proofPicPath = null;
      adopterIdPath = null;
      adopterIdBackPath = null;
      return await _navigationService.pushModalBottom(Routes.securemeetup_config_modal,
          data: SecureEdit(meetup: meetup));
    } catch (e) {
      debugPrint(e.toString());
      return null;
    }
  }

  Future<void> savePetImagePath(String type) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile == null) return;
    switch (type.toLowerCase()) {
      case "proofpicpath":
        {
          proofPicPath = pickedFile.path;
        }
      case "adopteridpath":
        {
          adopterIdPath = pickedFile.path;
        }
      case "adopteridbackpath":
        {
          adopterIdBackPath = pickedFile.path;
        }
    }

    notifyListeners();
  }

  List<String> approvalStatus = ["Valid", "Pending", "Invalid"];

  Future<void> getisApproved() async {
    int index = await _dialogService.showSelect(Message(
        description: "Select Status Of Application", items: approvalStatus));
    if (index != -1 && index < approvalStatus.length) {
      meetup!.approval = approvalStatus[index];
      notifyListeners();
    }
  }

  List<String> meetupApproval = ["Applied", "Rejected", "Accepted"];

  Future<void> getmeetupApproved() async {
    int index = await _dialogService.showSelect(Message(
        description: "Select Status Of Application", items: approvalStatus));
    if (index != -1 && index < approvalStatus.length) {
      meetup!.approval = approvalStatus[index];
      notifyListeners();
    }
  }

  void removeImagePath(String type) {
    switch (type.toLowerCase()) {
      case "proofpicpath":
        {
          proofPicPath = null;
        }
      case "adopteridpath":
        {
          adopterIdPath = null;
        }
      case "adopteridbackpath":
        {
          adopterIdBackPath = null;
        }
    }
    notifyListeners();
  }

  //<===========================================================Meetup Edit====================================================>

  bool initailizing = true;
  bool isUpdate = false;
  void setisUpdate(bool value) {
    isUpdate = value;
  }

  List<String> paymentStatus = ["Not Paid", "Paid"];

  Future<void> intialMeetupSetup(String userId, String adopterId) async {
    await getUser(userId, adopterId);
    await getpetuserId(donorUser!.userId);
    adopterNameController.text = adopterUser!.name ?? adopterUser!.email ?? "";
    if (applicationController.text.isEmpty) {
      applicationController.text = meetupApproval.first;
    }
    if (meets != null && (meetupId == null || meetupId!.isEmpty)) {
      meetupId = meets!.meetupId;
    }
    initailizing = false;
    notifyListeners();
  }

  Meetup? meets;

  Future<void> getMeetup(String meetupId) async {
    try {
      loading(true, loadingText: "Getting Meetup ....");
      var res = await _apiService.getMeetupsById(Meetup(meetupId: meetupId));
      if (res.errorCode == "PA0004") {
        meets = res.dataAs(Meetup.fromJson);

        await _navigationService.pushModalBottom(Routes.meetup_edit_modal,
            data: MeetupEdit(meetup: meets!));
      } else {
        await loading(false);
        await _dialogService.showApiError(res.data);
      }
    } catch (e) {
      debugPrint(e.toString());
      loading(false);
    } finally {
      loading(false);
    }
  }

  Future<void> getMeetupByUserId(String meetupId) async {
    try {
      loading(true, loadingText: "Getting Meetup ....");
      var res = await _apiService
          .getMeetupsByUserId(Meetup(userId: _globalService.getuser()!.userId));
      if (res.errorCode == "PA0004") {
        if (res.data is List && (res.data as List).isEmpty) {
          meets = null;
          return;
        }
        meets = res.dataAs(Meetup.fromJson);
      } else {
        await loading(false);
        await _dialogService.showApiError(res.data);
      }
    } catch (e) {
      debugPrint(e.toString());
      loading(false);
    } finally {
      loading(false);
    }
  }

  Future<Position?> getCurrentLocation() async {
    try {
      return await CurrentLocation().getCurrentPosition();
    } catch (e, s) {
      debugPrint("Error ${e.toString()} STack ${s.toString()}");
      _dialogService.showBeautifulToast(
          'Location is unavailable. You can choose a point on the map.');
    }
    return null;
  }

  String? longitude;
  String? latitude;
  Future<void> selectLocationonMaps() async {
    try {
      final result = await Navigator.push(
        _navigationService.navigatorKey.currentContext!,
        MaterialPageRoute(
            builder: (_) => OSMMapPickerScreen(
                  longitude: double.tryParse(longitude ?? '') ?? 74.3587,
                  latitude: double.tryParse(latitude ?? '') ?? 31.5204,
                  initialAddress: locationNameController.text,
                )),
      );

      if (result != null) {
        latitude = result['latitude'].toString();
        longitude = result['longitude'].toString();
        locationNameController.text =
            result['address']?.toString() ?? "$latitude, $longitude";
        notifyListeners();
      }
    } catch (e, s) {
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
    }
  }

  String? rawTime;
  Future<void> selectDateTime() async {
    DateTime? dateTime = await _dialogService.showDateTimePicker();
    if (dateTime != null) {
      rawTime = dateTime.toIso8601String();
      timeController.text = formatMeetupDateTime(rawTime);
    }
    notifyListeners();
  }

  List<String> meetupVerification = [
    'Pending',
    'Applied',
  ];
  Future<void> selectmeetupVerification() async {
    meetupVerification = ['Pending', 'Applied'];

    int index = await _dialogService.showSelect(Message(
        description: "Select verification request", items: meetupVerification));
    if (index != -1 && index < meetupVerification.length) {
      applicationController.text = meetupVerification[index];
      notifyListeners();
    }
  }

  Future<void> selectPet() async {
    if (pets == null) {
      return;
    }
    List<String>? petNames = [];
    for (var p in pets!) {
      petNames.add(p.name ?? "Not Known");
    }

    int index = await _dialogService
        .showSelect(Message(description: "Select Your Pet", items: petNames));
    if (index != -1 && index < petNames.length) {
      petName = pets![index].name;
      petId = pets![index].petId;
      petNameController.text = petName ?? "Enter Pet";
      notifyListeners();
    }
  }

  Future<void> updateMeetup(
    String meetupId,
    String petId,
    String location,
    String latitude,
    String longitude,
    bool isAcceptedByDonor,
    bool isAcceptedByAdopter, {
    String? donorVerificationRequest,
    String? adopterVerificationRequest,
  }) async {
    try {
      loading(true, loadingText: "Updating Meetup ....");

      final resolvedMeetupId = meetupId.isNotEmpty
          ? meetupId
          : (this.meetupId?.isNotEmpty ?? false)
              ? this.meetupId!
              : (meets?.meetupId?.isNotEmpty ?? false)
                  ? meets!.meetupId!
                  : "";

      final resolvedPetId = petId.isNotEmpty
          ? petId
          : (this.petId?.isNotEmpty ?? false)
              ? this.petId!
              : (meets?.petId?.isNotEmpty ?? false)
                  ? meets!.petId!
                  : "";

      Meetup updatedMeetup = Meetup(
        meetupId: resolvedMeetupId,
        petId: resolvedPetId,
        location: location,
        latitude: latitude,
        longitude: longitude,
        time: rawTime ?? timeController.text,
        isAcceptedByAdopter: isAcceptedByAdopter,
        isAcceptedByDonor: isAcceptedByDonor,
        addVerification: applicationController.text,
      );

      var res = await _apiService.updateMeetup(updatedMeetup);
      if (res.errorCode == "PA0004") {
        if (res.data != null) {
          try {
            final saved = res.dataAs(Meetup.fromJson);
            setData(saved);
          } catch (_) {}
        }
        _dialogService.showSuccess(text: "Updated Meetup");
        if (applicationController.text.toLowerCase() == "applied") {
          var verRes =
              await _apiService.addMeetupVerification(MeetupVerification(
            meetupId: resolvedMeetupId,
            adopterVerificationStatus: meetupVerification[0],
            paymentStatus: paymentStatus[0],
          ));
          if (verRes.errorCode == "PA0004") {
            _dialogService.showSuccess(text: "Updated Meetup");
          }
        }
      } else {
        await loading(false);
        await _dialogService.showApiError(res.data);
      }
    } catch (e) {
      debugPrint(e.toString());
      loading(false);
    } finally {
      loading(false);
    }
  }

  Future<void> deleteMeetup(
    String meetupId,
  ) async {
    try {
      loading(true, loadingText: "Deleting Meetup ....");

      var res = await _apiService.deleteMeetup(Meetup(meetupId: meetupId));
      if (res.errorCode == "PA0004") {
        _dialogService.showSuccess(text: "Deleted Meetup");
      } else {
        await loading(false);
        await _dialogService.showApiError(res.data);
      }
    } catch (e) {
      debugPrint(e.toString());
      loading(false);
    } finally {
      loading(false);
    }
  }

  Future<ReceiverModel> getReceiverInfo(String userId) async {
    try {
      var userRes = await _apiService.getUserinfo(SingleUser(userId: userId));
      if (userRes.errorCode == "PA0004") {
        return await userRes.dataAs(ReceiverModel.fromJson);
      } else {
        return ReceiverModel(userId: "");
      }
    } catch (e, s) {
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
      return ReceiverModel(userId: "");
    }
  }

  String getRole() {
    String role = _globalService.getuser()!.role.toString().toLowerCase();
    return role;
  }

  String? meetupId;
  ReceiverModel? donorUser;
  ReceiverModel? adopterUser;
  TextEditingController petNameController = TextEditingController();
  TextEditingController adopterNameController = TextEditingController();
  TextEditingController locationNameController = TextEditingController();
  TextEditingController timeController = TextEditingController();
  TextEditingController applicationController = TextEditingController();
  bool isAcceptedByDonor = false;
  bool isAcceptedByAdopter = false;
  String? petId;
  String? petName;
  Future<void> addMeetup(
    String userId,
    String receiverId,
    String petId,
    String donorId,
    String adopterId,
    String location,
    String latitude,
    String longitude,
    bool isAcceptedByDonor,
    bool isAcceptedByAdopter, {
    String? donorVerificationRequest,
    String? adopterVerificationRequest,
  }) async {
    try {
      loading(true, loadingText: "Add Meetup ....");

      if (donorUser == null || adopterUser == null) {
        await loading(false);
        await _dialogService.showApiError(ErrorResponse(
            message:
                'Could not load the meetup participants. Reopen the conversation and try again.',
            error: '604'));
        return;
      }
      // Fallback if values are null

      Meetup addMeetup = Meetup(
        petId: petId,
        donorId: donorId,
        adopterId: adopterId,
        location: location,
        latitude: latitude,
        longitude: longitude,
        time: rawTime ?? timeController.text,
        isAcceptedByAdopter: isAcceptedByAdopter,
        isAcceptedByDonor: isAcceptedByDonor,
        addVerification: applicationController.text,
      );

      var res = await _apiService.addMeetup(addMeetup);
      if (res.errorCode == "PA0004") {
        Meetup meetup = res.dataAs(Meetup.fromJson);
        setData(meetup);
        if ((meetup.addVerification ?? "pending").toLowerCase() == "pending") {
          _dialogService.showSuccess(text: "Add Meetup");
          return;
        }
        var verRes = await _apiService.addMeetupVerification(MeetupVerification(
          meetupId: meetup.meetupId ?? "",
          adopterVerificationStatus: meetupVerification[0],
          paymentStatus: paymentStatus[0],
        ));
        if (verRes.errorCode == "PA0004") {
          _dialogService.showSuccess(text: "Add Meetup");
        }
      } else {
        await loading(false);
        await _dialogService.showApiError(res.data);
      }
    } catch (e) {
      debugPrint(e.toString());
      loading(false);
    } finally {
      setisUpdate(true);
      loading(false);
      notifyListeners();
    }
  }

  void setMeetup(Meetup meets) {
    this.meets = meets;
  }

  void setDefault() {
    meets = null;
    payment = null;
    application = null;
    meetupId = null;
    petNameController.text = "";
    petId = null;
    petName = null;
    adopterNameController.text = "";
    locationNameController.text = "";
    longitude = null;
    latitude = null;
    rawTime = null;
    timeController.text = "";
    applicationController.text = "";
    isAcceptedByAdopter = false;
    isAcceptedByDonor = false;
  }

  void setData(Meetup meets) {
    this.meets = meets;
    meetupId = meets.meetupId;
    petNameController.text = meets.petName ?? "";
    petId = meets.petId;
    petName = meets.petName;
    adopterNameController.text = meets.adopterName ?? "";
    locationNameController.text = meets.location ?? "";
    longitude = meets.longitude;
    latitude = meets.latitude;
    rawTime = meets.time;
    timeController.text = formatMeetupDateTime(meets.time, fallback: "");
    applicationController.text = meets.addVerification ?? "";
    isAcceptedByAdopter = meets.isAcceptedByAdopter ?? false;
    isAcceptedByDonor = meets.isAcceptedByDonor ?? false;
  }

  void showPetInfo(String? petId) async {
    try {
      loading(true, loadingText: "Gathering Pet Info");
      var res = await _apiService.getPetById(SinglePet(petId: petId!));
      if (res.errorCode == "PA0004") {
        PetResponse pet = res.dataAs(PetResponse.fromJson);
        await _navigationService.pushModalBottom(Routes.pet_edit_modal,
            data: PetEditModal(pet: pet));
      }
    } catch (e) {
      loading(false);
      debugPrint(e.toString());
    } finally {
      loading(false);
    }
  }

  List<PetResponse>? pets;
  Future<void> getpetuserId(String userId) async {
    var petRes = await _apiService.getPetByUserId(SingleUser(userId: userId));

    if (petRes.errorCode == "PA0004") {
      // Parse the response
      pets = (petRes.data as List)
          .map((json) => PetResponse.fromJson(json as Map<String, dynamic>))
          .toList();

      // Get all names for the dialog
    }
  }

  Future<void> getUser(String userId, String adopterId) async {
    donorUser = await getReceiverInfo(userId);
    adopterUser = await getReceiverInfo(adopterId);
  }

  void setpet(String petId, petName) {
    this.petId = petId;
    this.petName = petName;
    petNameController = petName;
  }

  Future<void> getUserInfo(String id) async {
    _userModel.showLink(id);
  }

  void setacceptedbyDonor(bool value) {
    isAcceptedByDonor = value;
    notifyListeners();
  }

  void setacceptedbyAdopter(bool value) {
    if (!verificationLock) {
      isAcceptedByAdopter = value;
      notifyListeners();
    }
  }

  bool adopterverificationRequest = false;
  bool donorverificationRequest = false;
  void setadopterverificationRequest(bool value) {
    adopterverificationRequest = value;
    notifyListeners();
  }

  void setdonorverificationRequest(bool value) {
    donorverificationRequest = value;
    notifyListeners();
  }

  //<==================================================================Donor Verification=================================================>
  bool isAdopter = false;
  bool isDonor = false;
  Payment? payment;
  Future<void> getPaymentInfo(String adopterId) async {
    payment = null;
    if (meets?.meetupId == null) return;
    try {
      var res = await _apiService.getUserPaymentByUserId(
          Payment(userId: adopterId, meetupId: meets!.meetupId));
      if (res.errorCode == "PA0004") {
        payment = res.dataAs(Payment.fromJson);
        if (payment?.meetupId != meets?.meetupId) payment = null;
      }
    } catch (e, s) {
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
    }
  }

  ApplicationModel? application;
  Future<void> getApplicationInfo(String adopterId) async {
    application = null;
    if (meets?.meetupId == null) return;
    try {
      var res = await _apiService.getUserApplicationBYUserId(
          ApplicationModel(userId: adopterId, meetupId: meets!.meetupId));
      if (res.errorCode == "PA0004") {
        application = res.dataAs(ApplicationModel.fromJson);
        if (application?.meetupId != meets?.meetupId) application = null;
      }
    } catch (e, s) {
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
    }
  }

  void gotoVerificationPage() {
    _navigationService.pushNamed(Routes.userverification,
        data: null, args: TransitionType.slideTop);
  }

  bool verificationLock = true;
  void isLock() {
    if (meets?.isFreeAdoption == true) {
      verificationLock = false;
      return;
    }
    if (isAdopter && meets?.addVerification == "Applied") {
      if (payment != null && payment!.meetupId == meets?.meetupId) {
        verificationLock = false;
        return;
      }
      if (application != null &&
          application!.meetupId == meets?.meetupId &&
          application!.verificationStatus == "Approved") {
        verificationLock = false;
        return;
      }
    } else {
      verificationLock = false;
      return;
    }
    verificationLock = true;
    return;
  }

  void gotoPaymentPage() async {
    _navigationService.pushModalBottom(Routes.payment_modal,
        data: PaymentModal(
          user: _globalService.getuser()!,
          meetup: meets!,
        ));
  }

  Future<void> gotoApplicationPage() async {
    if (meets == null) return;
    final response = await _apiService.getUserApplicationBYUserId(
        ApplicationModel(userId: meets!.adopterId, meetupId: meets!.meetupId));
    if (response.errorCode == 'PA0004') {
      meets!.application = response.dataAs(ApplicationModel.fromJson);
    }
    await _navigationService.pushNamed(Routes.application,
        data: meets!, args: TransitionType.slideTop);
    await getApplicationInfo(meets!.adopterId ?? '');
    isLock();
    notifyListeners();
  }
}
