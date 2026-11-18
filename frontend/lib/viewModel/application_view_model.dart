import 'package:petadoption/helpers/error_handler.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/request_models/application_model.dart';
import 'package:petadoption/models/request_models/delete_user.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/viewModel/admin_view_models/user_admin_view_model.dart';
import 'package:petadoption/viewModel/base_view_model.dart';

import '../services/dialog_service.dart';
import '../services/navigation_service.dart';

UserAdminViewModel get _userModel => locator<UserAdminViewModel>();
NavigationService get navigationService => locator<NavigationService>();

class ApplicationViewModel extends BaseViewModel {
  IAPIService get _apiService => locator<IAPIService>();
  IDialogService get _dialogService => locator<IDialogService>();
  GlobalService get _globalService => locator<GlobalService>();
  List<ApplicationModel>? applications;
  List<ApplicationModel>? filteredApplications;

  String? verificationStatusFilter;
  String searchQuery = "";
  String? loadError;

  bool isAdmin() {
    return _globalService.getuser()?.role.toString().toLowerCase() == "admin";
  }

  Future<void> getApplications() async {
    loadError = null;
    try {
      loading(true);
      var applicationRes = await _apiService.getApplications();

      if (applicationRes.errorCode == "PA0004") {
        applications = (applicationRes.data as List)
            .map((json) =>
                ApplicationModel.fromJson(json as Map<String, dynamic>))
            .toList();

        for (var a in applications!) {
          var res = await _apiService
              .userInfoById(SingleUser(userId: a.userId ?? ""));
          if (res.errorCode == "PA0004") {
            a.user = res.dataAs(User.fromJson);
          }
        }

        _applyFilters();
      } else {
        loadError =
            'Could not load applications. Check your connection and refresh.';
        filteredApplications = [];
        notifyListeners();
        await loading(false);
        await _dialogService.showApiError(applicationRes.data);
      }
    } catch (e, s) {
      loadError =
          'Could not load applications. Check your connection and refresh.';
      filteredApplications = [];
      notifyListeners();
      _globalService.logError(
          "Error Occured When Fetching Applications", e.toString(), s);
    } finally {
      loading(false);
    }
  }

  void setVerificationStatusFilter(String? status) {
    verificationStatusFilter = status;
    _applyFilters();
  }

  void _applyFilters() {
    if (applications == null) return;

    filteredApplications = applications!.where((app) {
      final matchesStatus = verificationStatusFilter == null ||
          (app.verificationStatus ?? "").toLowerCase() ==
              verificationStatusFilter;

      final matchesSearch = searchQuery.isEmpty ||
          (app.user?.email ?? "").toLowerCase().contains(searchQuery);

      return matchesStatus && matchesSearch;
    }).toList();

    notifyListeners();
  }

  void setSearchQuery(String query) {
    searchQuery = query.toLowerCase();
    _applyFilters();
  }

  String tag = "Application ViewModel";
  List<Meetup>? meets;
  Future<void> gotoApplicatiopage(
      String userId, ApplicationModel application) async {
    try {
      loading(true);
      if (application.meetupId == null) {
        _dialogService
            .showBeautifulToast('This application is not linked to a meetup.');
        return;
      }
      var res = await _apiService
          .getMeetupsById(Meetup(meetupId: application.meetupId));
      if (res.errorCode == "PA0004") {
        meets = (res.data as List)
            .map((json) => Meetup.fromJson(json as Map<String, dynamic>))
            .toList();
      }
      if (res.errorCode == 'PA0004' && meets != null && meets!.isNotEmpty) {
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

  Future<ApplicationModel?> addApplication(ApplicationModel application) async {
    return _saveApplication(application, update: false);
  }

  Future<ApplicationModel?> updateApplication(
      ApplicationModel application) async {
    return _saveApplication(application, update: true);
  }

  Future<ApplicationModel?> _saveApplication(ApplicationModel application,
      {required bool update}) async {
    if (busy) return null;
    if (application.meetupId?.isNotEmpty != true) {
      _dialogService.showBeautifulToast(
          'Open a meetup before submitting an application.');
      return null;
    }
    setBusy(true);
    notifyListeners();
    try {
      await loading(true, loadingText: 'Saving application');
      final response = update
          ? await _apiService.updateApplication(application)
          : await _apiService.addApplication(application);
      if (response.errorCode != 'PA0004') {
        await _dialogService.showApiError(response.data);
        return null;
      }
      return application
          .copyWithModel(response.dataAs(ApplicationModel.fromJson));
    } catch (e) {
      _dialogService.showBeautifulToast(
          'Could not save your application. Check your connection and try again.');
      return null;
    } finally {
      await loading(false);
      setBusy(false);
      notifyListeners();
    }
  }
}
