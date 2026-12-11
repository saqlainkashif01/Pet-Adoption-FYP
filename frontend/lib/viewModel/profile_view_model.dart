import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:petadoption/helpers/current_location.dart';
import 'package:petadoption/helpers/error_handler.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/request_models/application_model.dart';
import 'package:petadoption/models/request_models/favourite.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/meetup_verification.dart';
import 'package:petadoption/models/response_models/payment.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/models/response_models/secure_meetup.dart';
import 'package:petadoption/models/response_models/user_verification.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/viewModel/admin_view_models/secureMeetup_admin_view_model.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import 'package:petadoption/viewModel/home_view_model.dart';
import 'package:petadoption/viewModel/startup_viewmodel.dart';
import 'package:petadoption/views/modals/admin_modals/pet_edit_modal.dart';
import 'package:petadoption/views/modals/detail_modal.dart';
import 'package:petadoption/views/modals/meetup_modal.dart';
import 'package:petadoption/views/modals/payment_modal.dart';

import '../models/hive_models/user.dart';
import '../models/request_models/delete_user.dart';
import '../models/response_models/user_profile.dart';
import '../helpers/identity_verification_helper.dart';
import '../services/dialog_service.dart';
import '../services/navigation_service.dart';
import '../services/preference_service.dart';
import '../services/transfer_payment_service.dart';
import '../models/message.dart';

IDialogService get dialogService => locator<IDialogService>();

class ProfileViewModel extends BaseViewModel {
  NavigationService get _navigationService => locator<NavigationService>();
  IAPIService get _apiService => locator<IAPIService>();

  GlobalService get _globalService => locator<GlobalService>();
  StartupViewModel get _startupViewModel => locator<StartupViewModel>();
  SecureMeetupAdminViewModel get _meetupModel =>
      locator<SecureMeetupAdminViewModel>();
  List<PetResponse>? pet;
  List<Favourite>? favorites;
  User? user;

  UserProfile? userProfile;

  String _unifiedVerificationStatus = IdentityVerificationHelper.statusUnverified;
  String get unifiedVerificationStatus => _unifiedVerificationStatus;

  Future<void> loadUnifiedVerificationStatus() async {
    final currentUser = user ?? _globalService.getuser();
    final effectiveUserId = currentUser?.userId;
    if (effectiveUserId == null) return;
    if (userProfile?.verificationStatus != null &&
        userProfile!.verificationStatus!.isNotEmpty) {
      _unifiedVerificationStatus =
          IdentityVerificationHelper.normalizeStatus(userProfile!.verificationStatus);
    }
    final status = await IdentityVerificationHelper.fetchUnifiedStatus(
      effectiveUserId,
      _apiService,
    );
    _unifiedVerificationStatus = status;
    notifyListeners();
  }

  ProfileViewModel() {
    _initializeData();
  }

  void _initializeData() {
    user = _globalService.getuser();
    if (user != null) {
      userProfile = UserProfile(
        name: user?.email?.split('@')[0] ?? "User",
        location: "Unknown",
        isActive: true,
      );
    }
  }

  String get userRole => _globalService.activeRole.isNotEmpty
      ? _globalService.activeRole
      : (user?.role ?? _globalService.getuser()?.role ?? "Adopter");

  // ─── Donor ⇄ Adopter session mode (MySQL role is never changed) ───
  bool get canSwitchMode => _globalService.canSwitchMode;
  bool get isPrimaryDonor => _globalService.canSwitchToAdopter;
  bool get isPrimaryAdopter => _globalService.canSwitchToDonor;
  bool get isAdopterMode => _globalService.activeRole.toLowerCase() == 'adopter';
  bool get isDonorMode => _globalService.activeRole.toLowerCase() == 'donor';
  bool get isSwitchedMode => _globalService.isSwitchedMode;
  bool switchingMode = false;

  Future<bool> _hasCompletedQuestionnaire() async {
    try {
      final res = await PreferenceService.fetch();
      final data = res['data'];
      return res['success'] == true &&
          data is Map &&
          [true, 1, '1'].contains(data['is_completed']);
    } catch (_) {
      return false;
    }
  }

  void _enterAdopterMode() {
    _globalService.setActiveRole('Adopter');
    notifyListeners();
    dialogService.showCustomPetDialog(
        "You're now in Adopter mode. Happy pet hunting!");
  }

  Future<void> switchToAdopterMode() async {
    if (switchingMode || !canSwitchMode) return;
    if (isPrimaryAdopter) {
      _globalService.setActiveRole('Adopter');
      notifyListeners();
      await dialogService.showCustomPetDialog(
        'Welcome back to Adopter mode! You can browse pets and submit adoption applications.',
      );
      return;
    }
    switchingMode = true;
    notifyListeners();
    try {
      if (await _hasCompletedQuestionnaire()) {
        _enterAdopterMode();
        return;
      }
      await dialogService.showAlert(Message(
        title: 'One quick step',
        description:
            'Please complete the Adopter Questionnaire once so we can match you with the right pets.',
        okText: 'Start Questionnaire',
      ));
      // Existing-user mode: saves preferences to this user_id, no new account.
      final result = await _navigationService.pushNamed(Routes.questionnaire,
          data: null, args: TransitionType.slideLeft);
      if (result == true || await _hasCompletedQuestionnaire()) {
        _enterAdopterMode();
        if (locator.isRegistered<HomeViewModel>()) {
          await locator<HomeViewModel>().getPets();
        }
      } else {
        await dialogService.showCustomPetDialog(
            'Questionnaire not completed. You are still in Donor mode.');
      }
    } finally {
      switchingMode = false;
      notifyListeners();
    }
  }

  Future<void> switchToDonorMode() async {
    if (switchingMode || !canSwitchMode) return;
    _globalService.setActiveRole('Donor');
    notifyListeners();
    if (isPrimaryAdopter) {
      await dialogService.showCustomPetDialog(
        'You are now in Donor mode! You can list and manage pets for adoption.',
      );
    } else {
      await dialogService.showCustomPetDialog('Welcome back to Donor mode!');
    }
  }

  // Editing state
  bool editMode = false;
  void seteditMode(bool editMode) {
    this.editMode = editMode;
    notifyListeners();
  }

  Future<MeetupVerification?> getMeetupVerification(String meetupId) async {
    try {
      var res = await _apiService
          .getMeetupVerificationById(MeetupVerification(meetupId: meetupId));
      if (res.errorCode == "PA0004") {
        return await res.dataAs(MeetupVerification.fromJson);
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

  void gotoVerifyPage(Meetup? meetup) {
    _navigationService.pushNamed(Routes.userverification,
        data: meetup, args: TransitionType.slideBottom);
  }

  void gotoPaymentInbox() =>
      _navigationService.pushNamed(Routes.transferPayments,
          data: null, args: TransitionType.slideRight);

  void gotoMyAdoptions() =>
      _navigationService.pushNamed(Routes.myAdoptions,
          data: null, args: TransitionType.slideRight);

  void gotoPostAdoptionCheckups() =>
      _navigationService.pushNamed(Routes.postAdoptionCheckups,
          data: null, args: TransitionType.slideRight);

  void gotoWelfareMonitor() =>
      _navigationService.pushNamed(Routes.welfareMonitor,
          data: null, args: TransitionType.slideRight);

  void gotoMyPets() =>
      _navigationService.pushNamed(Routes.myPetsPage,
          data: null, args: TransitionType.slideRight);

  void gotoAddPet() =>
      _navigationService.pushNamed(Routes.petpage,
          data: null, args: TransitionType.slideRight);

  Future<void> gotoOwnVerification() async {
    final currentUser = user ?? _globalService.getuser();
    final effectiveUserId =
        currentUser?.userId ?? _globalService.getuser()?.userId;
    Meetup? matchedMeetup;
    if (meets != null && meets!.isNotEmpty) {
      matchedMeetup = meets!.cast<Meetup?>().firstWhere(
        (m) => m?.adopterId == effectiveUserId || m?.userId == effectiveUserId,
        orElse: () => meets!.first,
      );
    }
    matchedMeetup ??= Meetup(
      userId: effectiveUserId,
      adopterId: effectiveUserId,
    );
    await _navigationService.pushNamed(Routes.userverification,
        data: {
          'meetup': matchedMeetup,
          'userId': effectiveUserId,
          'user': currentUser,
        },
        args: TransitionType.slideBottom);
    await loadUnifiedVerificationStatus();
  }

  void gotoPaymentPage(Meetup meetup) async {
    _navigationService.pushModalBottom(Routes.payment_modal,
        data: PaymentModal(
          user: _globalService.getuser()!,
          meetup: meetup,
        ));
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

  Future<UserVerification?> getuserVerification(String adopterId) async {
    try {
      var res = await _apiService
          .getUserVerificationByUserId(UserVerification(userId: adopterId));
      if (res.errorCode == "PA0004") {
        return await res.dataAs(UserVerification.fromJson);
      }
      return null;
    } catch (e, s) {
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
      return null;
    }
  }

  Future<SecureMeetup?> getSecureByMeetupId(String meetupId) async {
    try {
      var res = await _apiService
          .getSecureMeetupsByMeetupID(SecureMeetup(meetupId: meetupId));
      if (res.errorCode == "PA0004") {
        return await res.dataAs(SecureMeetup.fromJson);
      }
      return null;
    } catch (e, s) {
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
      return null;
    }
  }

  // Controllers

  void checkRole(Meetup meets) {
    if (meets.adopterId == _globalService.getuser()!.userId) {
      _meetupModel.isAdopter = true;
      _meetupModel.isDonor = false;
    } else {
      _meetupModel.isAdopter = false;
      _meetupModel.isDonor = true;
    }
  }

  Future<void> gotoMeetupModal(Meetup meetup) async {
    _meetupModel.setDefault();
    _meetupModel.setData(meetup);
    checkRole(meetup);
    _meetupModel.setisUpdate(true);
    await _meetupModel.getPaymentInfo(_globalService.getuser()!.userId);
    await _meetupModel.getApplicationInfo(_globalService.getuser()!.userId);
    _meetupModel.isLock();
    _navigationService.openModalBottomSheet(
        Routes.meetup_modal,
        MeetupModal(
          adopterId: meetup.adopterId ?? "",
          userId: meetup.donorId ?? "",
        ));
  }

  void gotoApplication(Meetup meetup) async {
    await _navigationService.pushNamed(Routes.application,
        data: meetup, args: TransitionType.slideTop);
    await getMeetupByUserId();
    notifyListeners();
  }

  List<Map<String, dynamic>> approvedApplicationsForMeetup = [];

  Future<void> loadApprovedApplicationsForMeetup() async {
    try {
      final currentUserId = _globalService.getuser()?.userId.toString();
      if (currentUserId == null || currentUserId.isEmpty) return;
      final res = await _apiService.getAdoptionApplications();
      if (res.errorCode == 'PA0004' && res.data is List) {
        final rawList = (res.data as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        const blockingStatuses = {
          'proposed',
          'scheduled',
          'reschedule_requested',
          'completed',
        };
        approvedApplicationsForMeetup = rawList.where((app) {
          final status = (app['status'] ?? '').toString().trim().toLowerCase();
          final donorId = (app['donor_id'] ?? '').toString().trim();
          final petId = (app['pet_id'] ?? '').toString().trim();
          final adopterId = (app['adopter_id'] ?? '').toString().trim();
          final petStatus = (app['pet_status'] ?? '').toString().trim().toLowerCase();
          final isAdopted = app['is_adopted'] == true || app['is_adopted'] == 1;
          final activeMeetups = int.tryParse(app['active_meetup_count']?.toString() ?? '0') ?? 0;
          final hasLocalMeetup = (meets ?? const <Meetup>[]).any((m) =>
              (m.petId?.toString().trim() ?? '') == petId &&
              (m.adopterId?.toString().trim() ?? '') == adopterId &&
              blockingStatuses.contains((m.status ?? 'proposed').toLowerCase().trim()));
          return status == 'approved' &&
              donorId == currentUserId &&
              adopterId != currentUserId &&
              petStatus != 'adopted' &&
              !isAdopted &&
              activeMeetups == 0 &&
              !hasLocalMeetup;
        }).toList();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('loadApprovedApplicationsForMeetup error: $e');
    }
  }

  Future<bool> respondToMeetup(
    String meetupId, {
    required String action,
    String? proposedTime,
    String? rescheduleNote,
  }) async {
    try {
      loading(true, loadingText: 'Updating meetup...');
      final res = await _apiService.respondToMeetup(
        meetupId,
        action: action,
        proposedTime: proposedTime,
        rescheduleNote: rescheduleNote,
      );
      if (res.errorCode == 'PA0004') {
        final msg = action == 'accept'
            ? 'Meetup confirmed!'
            : action == 'approve_reschedule'
                ? 'New meetup time approved!'
                : action == 'reschedule'
                    ? 'Reschedule request sent to donor.'
                    : 'Meetup invite declined.';
        dialogService.showBeautifulToast(msg);
        await getMeetupByUserId();
        await loadApprovedApplicationsForMeetup();
        return true;
      } else {
        await dialogService.showApiError(res.data);
        return false;
      }
    } catch (e) {
      debugPrint('respondToMeetup error: $e');
      dialogService.showBeautifulToast('Could not update meetup: $e');
      return false;
    } finally {
      loading(false);
    }
  }

  Future<void> completeMeetup(String meetupId) async {
    try {
      final res = await _apiService.completeMeetup(meetupId);
      if (res.errorCode == "PA0004") {
        String msg = 'Adoption confirmed! Pet has been marked as Adopted.';
        if (res.data is Map && res.data['message'] != null) {
          msg = res.data['message'].toString();
        } else if (res.data is String && res.data.toString().isNotEmpty) {
          msg = res.data.toString();
        }
        await dialogService.showCustomPetDialog(msg);
        final currentUserId = _globalService.getuser()?.userId;
        if (currentUserId != null) {
          await getPetAndMeetup(currentUserId);
        } else {
          await getMeetupByUserId();
        }
        if (locator.isRegistered<HomeViewModel>()) {
          await locator<HomeViewModel>().getPets();
        }
        notifyListeners();
      } else {
        await dialogService.showGlassyErrorDialog(
          res.data?.toString() ??
              'Unable to complete adoption handover at this time.',
        );
      }
    } catch (e, s) {
      debugPrint("Error completing meetup: $e $s");
      await dialogService.showGlassyErrorDialog(
          'Failed to complete adoption: ${e.toString()}');
    }
  }

  void goBack() async {
    await _navigationService.pushNamedAndRemoveUntil(Routes.home,
        args: TransitionType.slideLeft);
  }

  Color getColor(String isApproved) {
    switch (isApproved) {
      case "Approved":
        return Colors.green;

      case "Pending":
        return Colors.grey;

      case "Rejected":
        return Colors.red;

      default:
        return Colors.grey;
    }
  }

  String? path;
  void removeImagePath() {
    path = null;
    notifyListeners();
  }

  Future<void> saveImagePath() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile == null) return;
    path = pickedFile.path;

    notifyListeners();
  }

  Future<void> updateUserImage() async {
    if (path != null) {
      final status = await _apiService.uploadProfileImage(path!, user!.userId);
      if (status.data != null) {
        debugPrint("Upload success: ${status.data}");
      } else {
        debugPrint("Upload failed: ${status.errorCode}");
      }
    }
  }

  Future<void> updateUser(String phone, String location, String name) async {
    try {
      loading(true, loadingText: "Updating User");
      if (path != null) {
        await updateUserImage();
      }

      await updateRel(user!.role ?? "N/A", name, location);
      var updateUserRes = await _apiService.updateUser(User(
          userId: user!.userId,
          phoneNumber: phone,
          email: user!.email,
          deviceId: user!.deviceId,
          role: user!.role ?? "Adopter"));
      if (updateUserRes.errorCode == "PA0004") {
        debugPrint("User Updated SuccessFully");
        loading(false);
      } else {
        await dialogService.showGlassyErrorDialog(updateUserRes.data);
      }

      // ignore: empty_catches
    } catch (e, s) {
      debugPrint("Error ${e.toString()} \n Stack ${s.toString()}");
    } finally {
      loading(
        false,
      );
    }
  }

  Future<void> updateRel(String role, String name, String address) async {
    switch (role.toLowerCase()) {
      case "adopter":
        {
          var res = await _apiService.updateAdopter(UserProfile(
              name: name,
              location: address,
              adopterId: user!.userId,
              isActive: userProfile?.isActive ?? true));
          if (res.errorCode == "PA0004") {
            debugPrint("Adopter Updated Success Fully");
            loading(false);
          } else {
            await dialogService.showGlassyErrorDialog(res.data);
          }
        }
      case "donor":
        {
          var res = await _apiService.updateDonor(UserProfile(
              name: name,
              location: address,
              donorId: user!.userId,
              isActive: userProfile?.isActive ?? true));
          if (res.errorCode == "PA0004") {
            debugPrint("Donor Updated Success Fully");
            loading(false);
          } else {
            await dialogService.showGlassyErrorDialog(res.data);
          }
        }
    }
  }

  Future<UserProfile?> getUser() async {
    try {
      user = _globalService.getuser();
      if (user == null) return null;

      String userId = user!.userId;

      // Ensure we have a profile object for the UI
      userProfile ??= UserProfile(
        name: user?.email?.split('@')[0] ?? "User",
        location: "Unknown",
        isActive: true,
      );
      notifyListeners();

      var userRes = await _apiService.userInfoById(SingleUser(userId: userId));
      if (userRes.errorCode == "PA0004") {
        user = userRes.dataAs(User.fromJson);
      }

      var profileRes = await _apiService.getProfile(SingleUser(userId: userId));
      if (profileRes.errorCode == "PA0004") {
        userProfile = profileRes.dataAs(UserProfile.fromJson);
      }

      userProfile?.phonenumber = user?.phoneNumber ?? "";
      await loadUnifiedVerificationStatus();
      getPetAndMeetup(userId);

      return userProfile;
    } catch (e) {
      debugPrint("Error in getUser: $e");
    } finally {
      notifyListeners();
    }
    return userProfile;
  }

  Future<void> getPet(String userId) async {
    try {
      var resPet = await _apiService.getPetByUserId(SingleUser(userId: userId));
      if (resPet.errorCode == "PA0004") {
        try {
          pet = (resPet.data as List)
              .map((json) => PetResponse.fromJson(json as Map<String, dynamic>))
              .toList();
          debugPrint(pet!.first.name.toString());
        } catch (e) {
          debugPrint("Error ${e.toString()}");
        }
      } else {
        return;
      }
    } catch (e, s) {
      printError(error: e.toString(), stack: s.toString(), tag: tag);
    } finally {
      notifyListeners();
    }
  }

  String tag = "Profile View Model";
  List<SecureMeetup> securemeets = [];
  List<Meetup>? meets;
  Future<void> getMeetupByUserId() async {
    try {
      securemeets = [];
      var res = await _apiService
          .getMeetupsByUserId(Meetup(userId: _globalService.getuser()!.userId));

      if (res.errorCode == "PA0004") {
        meets = (res.data as List)
            .map((json) => Meetup.fromJson(json as Map<String, dynamic>))
            .toList();

        if (meets != null && meets!.isNotEmpty) {
          // 1️⃣ Get all locations in parallel
          await Future.wait(
            meets!.whereType<Meetup>().map((m) async {
              final existing = m.location?.trim();
              if (existing != null &&
                  existing.isNotEmpty &&
                  existing != 'Not known' &&
                  existing != 'null' &&
                  !existing.startsWith('Not Supported')) {
                return;
              }
              final lat = m.latitude;
              final lng = m.longitude;

              final address =
                  await CurrentLocation().getAddressFromLatLngString(lat, lng);
              if (address.isNotEmpty &&
                  address != 'Not known' &&
                  !address.startsWith('Not Supported')) {
                m.location = address;
              } else if (lat != null &&
                  lng != null &&
                  lat.isNotEmpty &&
                  lng.isNotEmpty) {
                m.location = '$lat, $lng';
              }
            }),
          );

          // 2️⃣ Get all verification/application/payment in parallel
          await Future.wait(
            meets!.map((m) async {
              final mv = await getMeetupVerification(m.meetupId ?? "");
              if (mv != null) {
                m.verificationmeetup = mv;
                if (mv.paymentStatus != null && mv.paymentStatus!.isNotEmpty) {
                  m.paymentStatus = mv.paymentStatus;
                }
                if (mv.paymentAmount != null && mv.paymentAmount! > 0) {
                  m.paymentAmount = mv.paymentAmount;
                }
                if (mv.adopterVerificationStatus != null && mv.adopterVerificationStatus!.isNotEmpty) {
                  m.adopterVerificationStatus = mv.adopterVerificationStatus;
                }
              }

              await Future.wait([
                if (m.verificationmeetup?.applicationId?.isNotEmpty ?? false)
                  () async {
                    m.application = await getApplicationInfo(
                        m.verificationmeetup!.applicationId!);
                  }(),
                if (m.adopterId?.isNotEmpty ?? false)
                  () async {
                    final uv = await getuserVerification(m.adopterId!);
                    if (uv != null) {
                      m.userVerification = uv;
                    }
                  }(),
                if (m.verificationmeetup?.paymentId?.isNotEmpty ?? false)
                  () async {
                    final pi = await getPaymentInfo(
                        m.verificationmeetup!.paymentId!);
                    if (pi != null) {
                      m.paymentInfo = pi;
                    }
                  }(),
                () async {
                  var res = await getSecureByMeetupId(m.meetupId ?? "");
                  if (res != null) {
                    res.meetupinfo = m;
                    res.location ??= m.location;
                    res.latitude ??= m.latitude;
                    res.longitude ??= m.longitude;
                    res.time ??= m.time;
                    securemeets.add(res);
                  } else if ((m.addVerification ?? "").toLowerCase() == "applied" ||
                      m.verificationmeetup != null ||
                      (m.status ?? "").toLowerCase() == "scheduled" ||
                      (m.status ?? "").toLowerCase() == "confirmed" ||
                      (m.isAcceptedByDonor == true &&
                          m.isAcceptedByAdopter == true)) {
                    final pendingSecure = SecureMeetup(
                      meetupId: m.meetupId,
                      approval: "Pending",
                      location: m.location,
                      latitude: m.latitude,
                      longitude: m.longitude,
                      time: m.time,
                    );
                    pendingSecure.meetupinfo = m;
                    securemeets.add(pendingSecure);
                  }
                }(),
              ]);

              if (m.paymentInfo == null && m.paymentAmount != null && m.paymentAmount! > 0) {
                m.paymentInfo = Payment(
                  paymentId: m.verificationmeetup?.paymentId ?? "1",
                  amount: m.paymentAmount,
                  userId: m.adopterId,
                  meetupId: m.meetupId,
                );
              }
            }),
          );

          // 3️⃣ Also check transfer payments to sync verified status across active meetups
          try {
            final paymentRequests = await TransferPaymentService.list(null);
            for (final req in paymentRequests) {
              final reqMap = Map<String, dynamic>.from(req as Map);
              final status = (reqMap['status'] ?? '').toString();
              if (['verified', 'approved', 'paid'].contains(status.toLowerCase())) {
                final reqMeetupId = reqMap['meetup_id']?.toString();
                final reqDonorId = reqMap['donor_id']?.toString();
                final reqAdopterId = reqMap['adopter_id']?.toString();
                final reqAmount = num.tryParse(reqMap['amount']?.toString() ?? '')?.toInt();

                for (final m in meets!) {
                  if ((reqMeetupId != null && m.meetupId == reqMeetupId) ||
                      (m.donorId == reqDonorId && m.adopterId == reqAdopterId)) {
                    m.paymentRequestStatus = 'Verified';
                    m.paymentStatus = 'Approved';
                    if (reqAmount != null && (m.paymentAmount == null || m.paymentAmount == 0)) {
                      m.paymentAmount = reqAmount;
                    }
                    if (m.verificationmeetup != null) {
                      m.verificationmeetup!.adopterVerificationStatus ??= 'Approved';
                    }
                    m.paymentInfo ??= Payment(
                      paymentId: reqMap['payment_id']?.toString() ?? '1',
                      amount: reqAmount ?? 0,
                      userId: m.adopterId,
                      meetupId: m.meetupId,
                    );
                  }
                }
              }
            }
          } catch (_) {}
        }
      }
    } catch (e) {
      debugPrint(e.toString());
    } finally {
      notifyListeners();
    }
  }

  Future<void> getPetAndMeetup(String userId) async {
    await Future.wait([
      getPet(userId),
      getMeetupByUserId(),
      getFavorites(userId),
    ]);
  }

  Future<void> getFavorites(String userId) async {
    try {
      var res = await _apiService.getFavourite(Favourite(userId: userId));
      if (res.errorCode == "PA0004") {
        favorites = (res.data as List)
            .map((json) => Favourite.fromJson(json as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint("Error fetching favorites: $e");
    } finally {
      notifyListeners();
    }
  }

  SecureMeetupAdminViewModel get _secureModel =>
      locator<SecureMeetupAdminViewModel>();
  Future<void> gotoEditSecure(SecureMeetup meetup) async {
    await _secureModel.gotoEditSecure(meetup);
    await getMeetupByUserId();
  }

  void logout() async {
    await _startupViewModel.logout();
  }

  void toggleEditMode() {
    editMode = !editMode;
    notifyListeners();
  }

  Future<void> gotopetDetail(PetResponse pet) async {
    final current = _globalService.getuser();
    final canEdit = _globalService.activeRole.toLowerCase() == 'donor' &&
        current?.userId == pet.donorId;
    await _navigationService.pushModalBottom(
        canEdit ? Routes.pet_edit_modal : Routes.detail_modal,
        data: canEdit ? PetEditModal(pet: pet) : DetailModal(pet: pet));
  }
}
