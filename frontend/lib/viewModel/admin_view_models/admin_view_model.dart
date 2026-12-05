import 'package:flutter/material.dart';
import '../../helpers/locator.dart';
import '../../models/selection_box_model.dart';
import '../../services/navigation_service.dart';
import '../startup_viewmodel.dart';

class AdminViewModel extends ChangeNotifier {
  int? expandedBoxId;
  StartupViewModel get _startupViewModel => locator<StartupViewModel>();
  NavigationService get _navigationService => locator<NavigationService>();
  final Map<int, List<String>> subItemsMap = {
    0: [
      'Manage Users',
      'Manage Adopters',
      'Manage Donors',
      'Identity Verification',
      'NGO Approvals'
    ],
    1: ['Pet Management'],
    2: ['Secure Meetup'],
    3: ['HealthInfo Management'],
    4: ['Animal Type', 'Breeds', 'Vaccination', 'Disease', 'Disability'],
    5: [
      'Application',
    ],
    6: [
      'Meetup Verification',
    ],
    7: ['Payment Requests'],
    8: ['Active Radar Alerts', 'Stray Management'],
  };

  final List<SelectionBox> boxes = [
    SelectionBox(id: 0, name: "User Management", image: "assets/images/user.png"),
    SelectionBox(id: 1, name: "Pet Management", image: "assets/images/login.png"),
    SelectionBox(
        id: 2, name: "Meetup Management", image: "assets/images/meetup.png"),
    SelectionBox(
        id: 3, name: "HealthInfo Management", image: "assets/images/health.png"),
    SelectionBox(
        id: 4, name: "General Management", image: "assets/images/settings.png"),
    SelectionBox(
        id: 5,
        name: "Application Management",
        image: "assets/images/application.png"),
    SelectionBox(
        id: 6,
        name: "Meetup Verification",
        image: "assets/images/user_verif.png"),
    SelectionBox(
        id: 7, name: 'Payments', image: 'assets/images/application.png'),
    SelectionBox(
        id: 8, name: 'Stray Monitor', image: 'assets/images/meetup.png'),
    SelectionBox(
        id: 10, name: 'Welfare Monitor', image: 'assets/images/health.png'),
  ];

  void toggleBox(int id) async {
    if (id == 10) {
      await _navigationService.pushNamed(Routes.welfareMonitor,
          data: null, args: TransitionType.slideRight);
      return;
    }
    if (expandedBoxId == id) {
      expandedBoxId = null; // collapse
    } else {
      expandedBoxId = id; // expand
    }
    notifyListeners();
  }

  void gotoApplicationPage() {}
  void onSubItemTapped(String title) async {
    switch (title.toLowerCase()) {
      case 'ngo approvals':
      case 'shelter approvals':
      case 'shelter & ngo approvals':
        await _navigationService.pushNamed(Routes.ngoAdmin,
            data: null, args: TransitionType.slideRight);
        break;
      case 'welfare monitor':
      case 'post-adoption welfare':
      case 'post-adoption welfare monitor':
        await _navigationService.pushNamed(Routes.welfareMonitor,
            data: null, args: TransitionType.slideRight);
        break;
      case 'active radar alerts':
      case 'stray radar':
      case 'radar alerts':
        await _navigationService.pushNamed(Routes.strayRadar,
            data: null, args: TransitionType.slideRight);
        break;
      case 'stray monitor':
      case 'stray management':
        {
          await _navigationService.pushNamed(Routes.strayAdmin,
              data: null, args: TransitionType.slideRight);
        }
        break;
      case 'payment requests':
        await _navigationService.pushNamed(Routes.transferPayments,
            data: null, args: TransitionType.slideRight);
        break;
      case 'identity verification':
        await _navigationService.pushNamed(Routes.identityAdmin,
            data: null, args: TransitionType.slideRight);
        break;
      case 'user management':
      case 'manage users':
      case 'config user':
        {
          await _navigationService.pushNamed(Routes.userAdmin,
              data: null, args: TransitionType.slideRight);
        }
        break;
      case 'manage adopters':
      case 'config adopter':
        {
          await _navigationService.pushNamed(Routes.adopterAdmin,
              data: null, args: TransitionType.slideRight);
        }
        break;
      case 'manage donors':
      case 'config donor':
        {
          await _navigationService.pushNamed(Routes.donorAdmin,
              data: null, args: TransitionType.slideRight);
        }
        break;
      case 'application':
        {
          await _navigationService.pushNamed(Routes.applicationadmin,
              data: null, args: TransitionType.slideRight);
        }
        break;

      case 'pet management':
      case 'pets config':
        {
          await _navigationService.pushNamed(Routes.petAdmin,
              data: null, args: TransitionType.slideRight);
        }
        break;
      case 'animal type':
        {
          await _navigationService.pushModalBottom(Routes.animal_config_modal,
              data: null);
        }
        break;
      case 'breeds':
        {
          await _navigationService.pushModalBottom(Routes.breed_config_modal,
              data: null);
        }

      case 'vaccination':
        {
          await _navigationService
              .pushModalBottom(Routes.vaccination_config_modal, data: null);
        }
      case 'disease':
        {
          await _navigationService.pushModalBottom(Routes.disease_config_modal,
              data: null);
        }
      case 'disability':
        {
          await _navigationService
              .pushModalBottom(Routes.disability_config_modal, data: null);
        }

      case 'secure meetup':
        {
          await _navigationService.pushNamed(
              data: null, Routes.secureAdmin, args: TransitionType.slideRight);
        }
      case 'healthinfo management':
      case 'healthinfo config':
        {
          await _navigationService.pushNamed(
              data: null, Routes.healthAdmin, args: TransitionType.slideRight);
        }
      case 'meetup verification':
        {
          await _navigationService.pushNamed(
              data: null, Routes.meetupverify, args: TransitionType.slideRight);
        }
    }
  }

  void logout() async {
    await _startupViewModel.logout();
  }
}
