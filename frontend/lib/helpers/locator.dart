import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:petadoption/helpers/current_location.dart';
import 'package:petadoption/helpers/image_processor.dart';
import 'package:petadoption/services/error_reporting_service.dart';
import 'package:petadoption/services/logging_service.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/repos/user_repo.dart';
import 'package:petadoption/services/db_service.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/http_service.dart';
import 'package:petadoption/services/pet_return_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/services/network_service.dart';
import 'package:petadoption/services/pref_service.dart';
import 'package:petadoption/viewModel/admin_view_models/admin_view_model.dart';
import 'package:petadoption/viewModel/admin_view_models/general_config_view_model.dart';
import 'package:petadoption/viewModel/admin_view_models/meetup_verification_model.dart';
import 'package:petadoption/viewModel/admin_view_models/pet_admin_view_model.dart';
import 'package:petadoption/viewModel/admin_view_models/secureMeetup_admin_view_model.dart';
import 'package:petadoption/viewModel/application_view_model.dart';
import 'package:petadoption/viewModel/authentication_view_model.dart';
import 'package:petadoption/viewModel/home_view_model.dart';
import 'package:petadoption/viewModel/message_view_model.dart';
import 'package:petadoption/viewModel/questionnaire_view_model.dart';
import 'package:petadoption/viewModel/stray_view_model.dart';
import 'package:petadoption/viewModel/notification_view_model.dart';
import 'package:petadoption/viewModel/user_verification_view_model.dart';

import '../viewModel/admin_view_models/adopter_admin_view_model.dart';
import '../viewModel/admin_view_models/donor_admin_view_model.dart';
import '../viewModel/admin_view_models/health_admin_view_model.dart';
import '../viewModel/admin_view_models/user_admin_view_model.dart';
import '../viewModel/detail_view_model.dart';
import '../viewModel/favourite_viewmodel.dart';
import '../viewModel/payment_view_model.dart';
import '../viewModel/search_view_model.dart';
import '../viewModel/pet_view_model.dart';
import '../viewModel/my_pets_view_model.dart';
import '../viewModel/profile_view_model.dart';
import '../viewModel/signup_view_model.dart';
import '../viewModel/startup_viewmodel.dart';

GetIt locator = GetIt.instance;

class LocatorInjector {
  static Future<void> setupLocator() async {
    try {
      // ============================================
      // 1. CORE SERVICES (No Dependencies)
      // ============================================
      locator.registerLazySingleton(() => NavigationService());
      locator.registerLazySingleton(() => PrefService());
      locator.registerLazySingleton(() => NetworkService());
      locator.registerLazySingleton(() => CurrentLocation());

      // 2. LOGGING SERVICE (Needed by GlobalService)
      locator.registerLazySingleton(() => LoggingService());

      // 3. HTTP & API SERVICES
      locator.registerLazySingleton(() => HttpService());
      locator.registerLazySingleton<IAPIService>(() => APIService());
      locator.registerLazySingleton(() => PetReturnService());

      // 4. GLOBAL SERVICE (Depends on LoggingService)
      locator.registerLazySingleton(() => GlobalService());

      // 5. ERROR REPORTING
      locator.registerLazySingleton<IErrorReportingService>(
              () => ErrorReportingService());
      locator.registerLazySingleton<IDialogService>(() => DialogService());

      // 6. IMAGE PROCESSOR
      locator.registerLazySingleton<ImageProcessor>(() => ImageProcessor());

      // 7. REPOSITORIES
      locator.registerLazySingleton<IHiveService<User>>(() => UserRepo());

      // ============================================
      // VIEW MODELS (Order doesn't matter as much)
      // ============================================
      locator.registerLazySingleton(() => AuthenticationViewModel());
      locator.registerLazySingleton(() => SignupViewModel());
      locator.registerLazySingleton(() => QuestionnaireViewModel());
      locator.registerLazySingleton(() => StartupViewModel());
      locator.registerLazySingleton(() => HomeViewModel());
      locator.registerLazySingleton(() => PetViewModel());
      locator.registerLazySingleton(() => AdminViewModel());
      locator.registerLazySingleton(() => UserAdminViewModel());
      locator.registerLazySingleton(() => AdopterAdminViewModel());
      locator.registerLazySingleton(() => DonorAdminViewModel());
      locator.registerLazySingleton(() => PetAdminViewModel());
      locator.registerLazySingleton(() => GeneralConfigViewModel());
      locator.registerLazySingleton(() => SecureMeetupAdminViewModel());
      locator.registerLazySingleton(() => HealthAdminViewModel());
      locator.registerLazySingleton(() => DetailViewModel());
      locator.registerLazySingleton(() => MessageViewModel());
      locator.registerLazySingleton(() => ProfileViewModel());
      locator.registerLazySingleton(() => FavouriteViewmodel());
      locator.registerLazySingleton(() => PaymentViewModel());
      locator.registerLazySingleton(() => SearchViewModel());
      locator.registerLazySingleton(() => MyPetsViewModel());
      locator.registerLazySingleton(() => ApplicationViewModel());
      locator.registerLazySingleton(() => UserVerificationViewModel());
      locator.registerLazySingleton(() => MeetupVerificationViewModel());
      locator.registerLazySingleton(() => StrayViewModel());
      locator.registerLazySingleton(() => NotificationViewModel());

      debugPrint("✅ All services registered successfully!");
    } catch (e) {
      debugPrint("❌ Error in setupLocator: ${e.toString()}");
    }
  }
}