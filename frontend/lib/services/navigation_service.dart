// ignore_for_file: constant_identifier_names, unused_import

import 'package:flutter/material.dart';
import '../views/transfer_payments.dart';
import '../views/admin_views/identity_admin.dart';
import '../views/stray/stray_radar_screen.dart';
import '../views/admin_views/stray_admin_monitor.dart';
import '../views/admin_views/ngo_admin_view.dart';
import '../views/my_pets_page.dart';
import '../screens/welfare/post_adoption_checkup_screen.dart';
import '../screens/welfare/welfare_monitor_screen.dart';
import '../screens/adoptions/my_adoptions_screen.dart';
import '../screens/donor/previously_donated_pets_screen.dart';
import '../screens/pet_return/return_status_tracker_screen.dart';
import '../views/admin_views/pet_return_admin.dart';
import '../models/pet_return_model.dart';
import '../views/notifications_screen.dart';
import 'package:petadoption/models/health_info.dart';
import 'package:petadoption/models/message.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/meetup_verification.dart';
import 'package:petadoption/models/response_models/secure_meetup.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/viewModel/detail_view_model.dart';
import 'package:petadoption/views/admin_views/admin.dart';
import 'package:petadoption/views/admin_views/admin_meetup_ver_details.dart';
import 'package:petadoption/views/admin_views/adopter_admin.dart';
import 'package:petadoption/views/admin_views/application_view_admin.dart';
import 'package:petadoption/views/adoption_pipeline_page.dart';
import 'package:petadoption/views/admin_views/donor_admin.dart';
import 'package:petadoption/views/admin_views/meetup_verification_admin.dart';
import 'package:petadoption/views/admin_views/pet_admin.dart';
import 'package:petadoption/views/admin_views/secure_admin_view.dart';
import 'package:petadoption/views/admin_views/user_admin.dart';
import 'package:petadoption/views/application_page.dart';
import 'package:petadoption/views/forgot_password.dart';
import 'package:petadoption/views/health_info.dart';
import 'package:petadoption/views/home.dart';
import 'package:petadoption/views/login.dart';
import 'package:petadoption/views/modals/admin_modals/adopter_edit_modal.dart';
import 'package:petadoption/views/modals/admin_modals/disease_config_modal.dart';
import 'package:petadoption/views/modals/admin_modals/disability_config_modal.dart';
import 'package:petadoption/views/modals/admin_modals/secure_edit_modal.dart';
import 'package:petadoption/views/modals/admin_modals/vaccination_config_modal.dart';
import 'package:petadoption/views/modals/admin_modals/breed_config_modal.dart';
import 'package:petadoption/views/modals/admin_modals/pet_edit_modal.dart';
import 'package:petadoption/views/modals/admin_modals/user_edit_modal.dart';
import 'package:petadoption/views/modals/animalBreed_modal.dart';
import 'package:petadoption/views/modals/animalDisability_modal.dart';
import 'package:petadoption/views/modals/animalDisease_modal.dart';
import 'package:petadoption/views/modals/animalType_modal.dart';
import 'package:petadoption/views/modals/admin_modals/animal_config_modal.dart';
import 'package:petadoption/views/modals/animal_Vaccination_modal.dart';
import 'package:petadoption/views/modals/meetup_modal.dart';
import 'package:petadoption/views/not_supported.dart';
import 'package:petadoption/views/pet_page.dart';
import 'package:petadoption/views/signup.dart';
import 'package:petadoption/views/startup.dart';
import 'package:petadoption/views/questionnaire/questionnaire_screen.dart';

import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import 'package:petadoption/views/user_verification_page.dart';
import '../helpers/locator.dart';
import '../views/admin_views/health_admin.dart';
import '../views/message_page.dart';
import '../views/modals/admin_modals/donor_edit_modal.dart';
import '../views/modals/admin_modals/health_info_modal.dart';
import '../views/modals/admin_modals/meetup_edit_modal.dart';
import '../views/modals/admin_modals/userlink_modal.dart';
import '../views/modals/detail_modal.dart';
import '../models/response_models/pet_response.dart';
import '../views/modals/payment_modal.dart';
import 'global_service.dart';

final RouteObserver<ModalRoute<void>> routeObserver =
    RouteObserver<ModalRoute<void>>();

class Routes {
  Routes._();

  static const String startup = "/";
  static const String home = "home";
  static const String login = "login";
  static const String transferPayments = 'transferPayments';
  static const String identityAdmin = 'identityAdmin';
  static const String forgotpassword = "forgotpassword";
  static const String dashboard = "dashboard";
  static const String message = "message";
  static const String message_info = "message_info";
  static const String meetupverify = 'meetupverify';
  static const String notSupported = "notSupported";
  static const String adminmeetupverification = 'adminmeetupverification';
  static const String signup = "signup";
  static const String userverification = 'userverification';
  static const String application = "application";
  static const String applicationadmin = "applicationadmin";
  static const String admin = "admin";
  static const String petpage = "petpage";
  static const String healthinfo = "healthinfo";
  static const String animalType_modal = "animalType_modal";
  static const String animalBreed_modal = "animalBreed_modal";
  static const String user_edit_modal = "user_edit_modal";
  static const String user_link_modal = "user_link_modal";
  static const String donor_edit_modal = "donor_edit_modal";
  static const String adopter_edit_modal = "adopter_edit_modal";
  static const String pet_edit_modal = "pet_edit_modal";
  static const String health_modal = "health_modal";
  static const String userAdmin = "userAdmin";
  static const String adopterAdmin = "adopterAdmin";
  static const String donorAdmin = "donorAdmin";
  static const String petAdmin = "petAdmin";
  static const String healthAdmin = "healthAdmin";
  static const String secureAdmin = "secureAdmin";
  static const String animal_config_modal = "animal_config_modal";
  static const String breed_config_modal = "breed_config_modal";
  static const String vaccination_config_modal = " vaccination_config_modal";
  static const String disease_config_modal = "disease_config_modal";
  static const String disability_config_modal = "disability_config_modal";
  static const String securemeetup_config_modal = "securemeetup_config_modal";
  static const String meetup_edit_modal = "meetup_edit_modal";
  static const String vaccination_modal = "vaccination_modal";
  static const String disability_modal = "disability_modal";
  static const String disease_modal = "disease_modal";
  static const String detail_modal = "detail_modal";
  static const String meetup_modal = "meetup_modal";
  static const String payment_modal = "payment_modal";
  static const String questionnaire = "questionnaire";
  static const String strayRadar = "strayRadar";
  static const String strayAdmin = "strayAdmin";
  static const String ngoAdmin = "ngoAdmin";
  static const String postAdoptionCheckups = "postAdoptionCheckups";
  static const String adoptionPipeline = "adoptionPipeline";
  static const String welfareMonitor = "welfareMonitor";
  static const String myAdoptions = "myAdoptions";
  static const String myAdoptionsPage = "myAdoptionsPage";
  static const String myPetsPage = "myPetsPage";
  static const String previouslyDonatedPets = "previouslyDonatedPets";
  static const String returnStatusTracker = "returnStatusTracker";
  static const String petReturnAdmin = "petReturnAdmin";
  static const String notifications = "notifications";
}

class NavigationService {
  // ************************** **************************

  final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey(debugLabel: "navigator");
  GlobalService get _globalService => locator<GlobalService>();

  // ************************** **************************

  Future popWithResult({required dynamic result}) async {
    if (navigatorKey.currentState?.canPop() == true) {
      _globalService.log('Go Back with Result');
      return navigatorKey.currentState?.pop(result);
    } else {
      _globalService.log('No page to pop with result');
      // Handle the case when there's no page to pop to
      // e.g., show a message or disable the button
      debugPrint("No page to pop to");
    }
  }

  Future popDialog({required dynamic result}) async {
    if (navigatorKey.currentState?.canPop() == true) {
      _globalService.log('Close Dialog');
      return navigatorKey.currentState?.pop(result);
    } else {
      _globalService.log('No page to pop with dialog');
      // Handle the case when there's no page to pop to
      // e.g., show a message or disable the button
      debugPrint("No page to pop to");
    }
  }

  Future pop() async {
    if (navigatorKey.currentState?.canPop() == true) {
      _globalService.log('Go Back');
      return navigatorKey.currentState?.pop();
    } else {
      _globalService.log('No page to pop to');
      // Handle the case when there's no page to pop to
      // e.g., show a message or disable the button
      debugPrint("No page to pop to");
    }
  }

  Future<dynamic> pushModalBottom(String path, {required dynamic data}) async {
    _globalService.log('Open {$path}\' Modal');
    return await openModalBottomSheet(path, data);
  }

  Future pushNamed(String path,
      {required dynamic data, required TransitionType args}) async {
    _globalService.log('Go to {$path}\' Page');
    return await navigatorKey.currentState?.pushNamed(
      path,
      arguments: [args, data],
    );
  }

  Future pushReplacementNamed(String path,
      {required TransitionType args}) async {
    _globalService.log('Go to {$path}\' Page');
    return await navigatorKey.currentState?.pushReplacementNamed(
      path,
      arguments: [args],
    );
  }

  // ignore: prefer_function_declarations_over_variables
  final removeAllOldRoutes = (Route<dynamic> route) => false;

  Future navigateToReset(String path, {required TransitionType args}) async {
    _globalService.log('Go to {$path}\' Page');
    return await navigatorKey.currentState?.pushNamedAndRemoveUntil(
      path,
      removeAllOldRoutes,
      arguments: [args],
    );
  }

  Future<dynamic> openModalBottomSheet(String path, dynamic data) async {
    switch (path) {
      case Routes.animalType_modal:
        {
          return await showBarModalBottomSheet(
            expand: true,
            context: navigatorKey.currentContext!,
            backgroundColor: Colors.transparent,
            builder: (context) => AnimaltypeModal(
                //  invoice: data,
                ),
          );
        }
      case Routes.adopter_edit_modal:
        {
          return await showBarModalBottomSheet(
            expand: true,
            context: navigatorKey.currentContext!,
            backgroundColor: Colors.transparent,
            builder: (context) => AdopterEditModal(
              user: data.user,
            ),
          );
        }
      case Routes.user_link_modal:
        {
          return await showBarModalBottomSheet(
            expand: true,
            context: navigatorKey.currentContext!,
            backgroundColor: Colors.transparent,
            builder: (context) => UserLinkModal(
              user: data.user,
              userProfile: data.userProfile, pets: data.pets,
              //  invoice: data,
            ),
          );
        }

      case Routes.animalBreed_modal:
        {
          return await showBarModalBottomSheet(
            expand: true,
            context: navigatorKey.currentContext!,
            backgroundColor: Colors.transparent,
            builder: (context) => data is Widget
                ? data
                : AnimalbreedModal(
                    petId: data.petId,
                  ),
          );
        }

      case Routes.user_edit_modal:
        {
          showBarModalBottomSheet(
            expand: true,
            context: navigatorKey.currentContext!,
            backgroundColor: Colors.transparent,
            builder: (context) => UserEditModal(
              user: data.user,
            ),
          );
        }
        break;
      case Routes.donor_edit_modal:
        {
          showBarModalBottomSheet(
            expand: true,
            context: navigatorKey.currentContext!,
            backgroundColor: Colors.transparent,
            builder: (context) => DonorEditModal(
              user: data.user,
            ),
          );
        }
        break;
      case Routes.pet_edit_modal:
        {
          showBarModalBottomSheet(
            expand: true,
            context: navigatorKey.currentContext!,
            backgroundColor: Colors.transparent,
            builder: (context) => PetEditModal(
              pet: data.pet,
            ),
          );
        }
        break;

      case Routes.animal_config_modal:
        {
          showBarModalBottomSheet(
            expand: true,
            context: navigatorKey.currentContext!,
            backgroundColor: Colors.transparent,
            builder: (context) => AnimalConfigModal(),
          );
        }
        break;
      case Routes.breed_config_modal:
        {
          showBarModalBottomSheet(
              expand: true,
              context: navigatorKey.currentContext!,
              backgroundColor: Colors.transparent,
              builder: (context) => BreedConfigModal());
        }
        break;

      case Routes.vaccination_config_modal:
        {
          showBarModalBottomSheet(
              expand: true,
              context: navigatorKey.currentContext!,
              backgroundColor: Colors.transparent,
              builder: (context) => VaccinationConfig());
        }
        break;
      case Routes.disease_config_modal:
        {
          showBarModalBottomSheet(
              expand: true,
              context: navigatorKey.currentContext!,
              backgroundColor: Colors.transparent,
              builder: (context) => DiseaseConfigModal());
        }
        break;
      case Routes.disability_config_modal:
        {
          showBarModalBottomSheet(
              expand: true,
              context: navigatorKey.currentContext!,
              backgroundColor: Colors.transparent,
              builder: (context) => DisabilityConfigModal());
        }
        break;

      case Routes.securemeetup_config_modal:
        {
          final secureMeetup = data is SecureEdit
              ? data.meetup
              : (data is SecureMeetup ? data : (data?.meetup as SecureMeetup?));
          showBarModalBottomSheet(
              expand: true,
              context: navigatorKey.currentContext!,
              backgroundColor: Colors.transparent,
              builder: (context) => SecureEdit(
                    meetup: secureMeetup ?? SecureMeetup(),
                  ));
        }
        break;
      case Routes.meetup_edit_modal:
        {
          showBarModalBottomSheet(
              expand: true,
              context: navigatorKey.currentContext!,
              backgroundColor: Colors.transparent,
              builder: (context) => MeetupEdit(
                    meetup: data.meetup,
                  ));
        }
        break;

      case Routes.disability_modal:
        {
          showBarModalBottomSheet(
              expand: true,
              context: navigatorKey.currentContext!,
              backgroundColor: Colors.transparent,
              builder: (context) =>
                  AnimalDisabilityModal(animalId: data.animalId));
        }
        break;

      case Routes.disease_modal:
        {
          showBarModalBottomSheet(
              expand: true,
              context: navigatorKey.currentContext!,
              backgroundColor: Colors.transparent,
              builder: (context) =>
                  AnimalDiseaseModal(animalId: data.animalId));
        }
        break;
      case Routes.payment_modal:
        {
          showBarModalBottomSheet(
              expand: true,
              context: navigatorKey.currentContext!,
              backgroundColor: Colors.transparent,
              builder: (context) => PaymentModal(
                    meetup: data.meetup,
                    user: data.user,
                  ));
        }
        break;
      case Routes.vaccination_modal:
        {
          showBarModalBottomSheet(
              expand: true,
              context: navigatorKey.currentContext!,
              backgroundColor: Colors.transparent,
              builder: (context) =>
                  AnimalVaccinationModal(animalId: data.animalId));
        }
        break;
      case Routes.detail_modal:
        {
          final pet = data is DetailModal
              ? data.pet
              : (data is PetResponse ? data : null);
          if (pet != null) {
            locator<DetailViewModel>().prepareForPet(pet, notify: false);
            showBarModalBottomSheet(
                expand: true,
                context: navigatorKey.currentContext!,
                backgroundColor: Colors.transparent,
                builder: (context) => DetailModal(pet: pet));
          }
        }
        break;

      case Routes.health_modal:
        {
          showBarModalBottomSheet(
              expand: true,
              context: navigatorKey.currentContext!,
              backgroundColor: Colors.transparent,
              builder: (context) => HealthInfoModal(info: data.info));
        }

      case Routes.meetup_modal:
        {
          showBarModalBottomSheet(
              expand: true,
              context: navigatorKey.currentContext!,
              backgroundColor: Colors.transparent,
              builder: (context) => MeetupModal(
                    adopterId: data.adopterId,
                    userId: data.userId,
                  ));
        }
    }
  }

  Future pushNamedAndRemoveUntil(String path,
      {required TransitionType args}) async {
    _globalService.log('Go to {$path}\' Page');
    return await navigatorKey.currentState?.pushNamedAndRemoveUntil(
      path,
      removeAllOldRoutes,
      arguments: [args],
    );
  }
}

class NotFound extends StatelessWidget {
  const NotFound({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 0, 0, 0),
      body: SizedBox(
        width: MediaQuery.of(context).size.width,
        height: MediaQuery.of(context).size.height,
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.max,
          children: <Widget>[
            Text(
              "An error occurred.",
              textAlign: TextAlign.center,
              // style: Theme.of(context).textTheme.display1.copyWith(
              //       color: const Color.fromARGB(255, 255, 255, 255),
              //     ),
            ),
          ],
        ),
      ),
    );
  }
}

class RouteManager {
  RouteManager._();

  static Route<dynamic> generateRoute(RouteSettings settings) {
    TransitionType transition;
    dynamic data;
    if (settings.arguments != null) {
      var args = settings.arguments as List<dynamic>;
      transition = args[0] as TransitionType;
      if (args.length > 1) {
        data = args[1];
      }
    } else {
      transition = TransitionType.fade;
    }

    switch (settings.name) {
      case Routes.userverification:
        {
          Meetup? meetup;
          String? userId;
          if (data is Meetup) {
            meetup = data;
          } else if (data is User) {
            userId = data.userId;
            meetup = Meetup(userId: userId, adopterId: userId);
          } else if (data is String) {
            userId = data;
            meetup = Meetup(userId: userId, adopterId: userId);
          } else if (data is Map) {
            if (data['meetup'] is Meetup) {
              meetup = data['meetup'] as Meetup;
            }
            if (data['userId'] is String) {
              userId = data['userId'] as String;
            } else if (data['user'] is User) {
              userId = (data['user'] as User).userId;
            }
          }
          final currentUserId = locator<GlobalService>().getuser()?.userId;
          final isAdmin =
              locator<GlobalService>().getuser()?.role?.toLowerCase() == 'admin';
          if (userId == null) {
            if (isAdmin) {
              userId = meetup?.adopterId ?? meetup?.userId ?? currentUserId;
            } else {
              userId = currentUserId;
            }
          }
          meetup ??= Meetup(userId: userId, adopterId: userId);
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return UserVerificationPage(
                meetup: meetup,
                userId: userId,
              );
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.adminmeetupverification:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return MeetupVerificationDetailPage(
                meetupVerification: data as MeetupVerification,
              );
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.application:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return ApplicationPage(
                meet: data as Meetup,
              );
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.meetupverify:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return MeetupVerificationAdmin();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }

      case Routes.notSupported:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return NotSupportedPage();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.applicationadmin:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return ApplicationAdmin();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.signup:
      case Routes.transferPayments:
      case Routes.identityAdmin:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              if(settings.name==Routes.identityAdmin)return const IdentityAdminPage();
              return settings.name == Routes.transferPayments
                  ? TransferPaymentsPage(
                      meetup: settings.arguments is Meetup
                          ? settings.arguments as Meetup
                          : null)
                  : SignupPage();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.questionnaire:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return const QuestionnaireScreen(); 
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.strayRadar:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return const StrayRadarScreen();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.notifications:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return const NotificationsScreen();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.strayAdmin:
        {
          final initialFilter = (data is String) ? data : null;
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return AdminStrayMonitorScreen(initialFilter: initialFilter);
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.ngoAdmin:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return const NgoAdminView();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.postAdoptionCheckups:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return const PostAdoptionCheckupScreen();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.adoptionPipeline:
        {
          final argsMap = data is Map ? data : const {};
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return AdoptionPipelinePage(
                initialPetId: argsMap['petId']?.toString(),
                initialPetName: argsMap['petName']?.toString(),
                initialTabIndex:
                    int.tryParse(argsMap['initialTab']?.toString() ?? '0') ?? 0,
              );
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.welfareMonitor:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return const WelfareMonitorScreen();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.myAdoptions:
      case Routes.myAdoptionsPage:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return const MyAdoptionsScreen();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.petAdmin:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return PetAdmin();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }

      case Routes.home:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return ExitConfirmationWrapper(child: Home());
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.login:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return LoginPage();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.forgotpassword:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return ForgotPasswordPage();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.startup:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return Startup();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }

      case Routes.adopterAdmin:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return AdopterAdmin();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.donorAdmin:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return DonorAdmin();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }

      case Routes.secureAdmin:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return SecureAdminView();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }

      case Routes.healthinfo:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return HealthInfo(
                info: data as HealthInfoModel,
              );
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }

      case Routes.admin:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return AdminPage();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.petpage:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return PetPage();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.myPetsPage:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return const MyPetsPage();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.previouslyDonatedPets:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              int tabIndex = 0;
              int? petId;
              int? reqId;
              if (data is int) {
                tabIndex = data;
              } else if (data is Map) {
                tabIndex = int.tryParse(data['initialTabIndex']?.toString() ?? '') ?? 0;
                petId = int.tryParse(data['petId']?.toString() ?? data['pet_id']?.toString() ?? '');
                reqId = int.tryParse(data['returnRequestId']?.toString() ??
                    data['requestId']?.toString() ??
                    data['return_request_id']?.toString() ?? '');
              }
              return PreviouslyDonatedPetsScreen(
                initialTabIndex: tabIndex,
                highlightPetId: petId,
                highlightRequestId: reqId,
              );
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.returnStatusTracker:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              int? reqId;
              PetReturnRequest? initialReq;
              if (data is PetReturnRequest) {
                initialReq = data;
              } else if (data is int) {
                reqId = data;
              } else if (data is Map) {
                reqId = int.tryParse(data['returnRequestId']?.toString() ??
                    data['requestId']?.toString() ??
                    data['return_request_id']?.toString() ?? '');
              }
              return ReturnStatusTrackerScreen(
                initialRequest: initialReq,
                requestId: reqId,
              );
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.petReturnAdmin:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              int? reqId;
              int? petId;
              if (data is int) {
                reqId = data;
              } else if (data is Map) {
                reqId = int.tryParse(data['returnRequestId']?.toString() ??
                    data['requestId']?.toString() ??
                    data['return_request_id']?.toString() ?? '');
                petId = int.tryParse(data['petId']?.toString() ?? data['pet_id']?.toString() ?? '');
              }
              return PetReturnAdminPage(
                highlightRequestId: reqId,
                highlightPetId: petId,
              );
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.userAdmin:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return UserAdmin();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }

      case Routes.healthAdmin:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return HealthAdmin();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      case Routes.message:
        {
          return PageRouteBuilder(
            pageBuilder: (BuildContext context, Animation<double> animation,
                Animation<double> secondaryAnimation) {
              return MessagePage();
            },
            transitionsBuilder: (BuildContext context,
                Animation<double> animation,
                Animation<double> secondaryAnimation,
                Widget child) {
              return _transitionsBuilder(transition, animation, child);
            },
          );
        }
      default:
        {
          return _errorPage();
        }
    }
  }

  static Widget _transitionsBuilder(
      TransitionType type, Animation<double> animation, Widget child) {
    switch (type) {
      case TransitionType.slideRight:
        {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(
                parent: animation,
                curve: Curves.fastOutSlowIn,
              ),
            ),
            child: child,
          );
        }
      case TransitionType.slideLeft:
        {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(-1.0, 0.0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          );
        }
      case TransitionType.slideTop:
        {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.0, -1.0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          );
        }
      case TransitionType.slideBottom:
        {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.0, 1.0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          );
        }
      case TransitionType.fade:
        {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        }
      case TransitionType.scale:
        {
          return ScaleTransition(
            scale: Tween<double>(
              begin: 0.0,
              end: 1.0,
            ).animate(animation),
            child: child,
          );
        }
      case TransitionType.rotate:
        {
          return RotationTransition(
            turns: Tween<double>(
              begin: 0.0,
              end: 1.0,
            ).animate(animation),
            child: child,
          );
        }
      case TransitionType.size:
        {
          return Align(
            child: SizeTransition(
              sizeFactor: animation,
              child: child,
            ),
          );
        }
      case TransitionType.scaleRotate:
        {
          return ScaleTransition(
            scale: Tween<double>(
              begin: 0.0,
              end: 1.0,
            ).animate(
              CurvedAnimation(
                parent: animation,
                curve: Curves.fastOutSlowIn,
              ),
            ),
            child: RotationTransition(
              turns: Tween<double>(
                begin: 0.0,
                end: 1.0,
              ).animate(
                CurvedAnimation(
                  parent: animation,
                  curve: Curves.linear,
                ),
              ),
              child: child,
            ),
          );
        }
    }
  }

  static Route<dynamic> _errorPage() {
    return MaterialPageRoute(
      builder: (BuildContext context) {
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Navigation Error',
            ),
          ),
          body: const Center(
            child: Text(
              'Navigation Error',
            ),
          ),
        );
      },
    );
  }
}

enum TransitionType {
  slideRight,
  slideLeft,
  slideTop,
  slideBottom,
  fade,
  scale,
  rotate,
  size,
  scaleRotate,
}

class ExitConfirmationWrapper extends StatefulWidget {
  final Widget child;

  const ExitConfirmationWrapper({super.key, required this.child});

  @override
  State<ExitConfirmationWrapper> createState() =>
      _ExitConfirmationWrapperState();
}

class _ExitConfirmationWrapperState extends State<ExitConfirmationWrapper>
    with RouteAware {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() {
    // Came back to this screen
  }

  Future<bool> _onWillPop() async {
    final dialogService = locator<IDialogService>();
    final confirm = await dialogService.showSelectionDialog(
      message: Message(
        title: 'Exit App',
        description: 'Do you really want to exit the app?',
        okText: 'Yes',
        cancelText: 'No',
      ),
    );

    return confirm;
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: widget.child,
    );
  }
}
