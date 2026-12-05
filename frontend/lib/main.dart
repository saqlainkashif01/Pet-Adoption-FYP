// ignore_for_file: unused_local_variable

import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:hive_flutter/adapters.dart';
import 'package:petadoption/firebase_options.dart';
import 'package:petadoption/helpers/constants.dart';
import 'package:petadoption/helpers/error_handler.dart';
import 'package:petadoption/helpers/image_processor.dart';
import 'package:petadoption/services/db_service.dart';
import 'package:petadoption/services/error_reporting_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/logging_service.dart';
import 'package:petadoption/services/network_service.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/services/pref_service.dart';
import 'package:petadoption/themes/pet_theme.dart';
import 'package:provider/provider.dart';

import 'package:path_provider/path_provider.dart' as path_provider;

import 'helpers/provider.dart';
import 'models/hive_models/user.dart';
import 'services/navigation_service.dart';

String tag = "main";

void main() {
  var appStarted = false;
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ));

      // 🚀 MOVED THIS HERE: Now it bypasses SSL before any services initialize!

      registerLoader();

      // FIX: Launch a temporary screen FIRST so EasyLoading has a canvas to draw on
      runApp(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          builder: EasyLoading.init(),
          home: const Scaffold(
            backgroundColor: Color(0xFFFAF6F0),
            body: SizedBox(), // Blank screen behind the loading spinner
          ),
        ),
      );

      // The overlay is only available after MaterialApp builds its first frame.
      await WidgetsBinding.instance.endOfFrame;
      EasyLoading.show(status: 'Initializing...');

      try {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          ).timeout(const Duration(seconds: 60), onTimeout: () {
            print("⚠️ Firebase initialization timeout");
            throw Exception("Firebase initialization timeout");
          });
        }
        print("✅ Firebase initialized successfully");
      } catch (e) {
        print("❌ Firebase initialization failed: $e");
        EasyLoading.showError('Firebase Error: $e');
        await Future.delayed(
            const Duration(seconds: 3)); // Let user read the error
        rethrow;
      }

      try {
        await LocatorInjector.setupLocator();
        if (PUBLISH_KEY.isNotEmpty) Stripe.publishableKey = PUBLISH_KEY;
        await Hive.initFlutter();

        await configSettingsWithTimeout();
        print("✅ All configurations loaded successfully");
      } catch (e) {
        print("❌ Config settings failed: $e");
        EasyLoading.showError('Configuration Error: $e');
        await Future.delayed(const Duration(seconds: 3));
        rethrow;
      }

      await EasyLoading.dismiss();

      // INIT COMPLETE: Now launch the REAL app
      runApp(const MyApp());
      appStarted = true;
    },
    (Object error, StackTrace stack) {
      debugPrint("Global Error: $error");
      debugPrint("Stack Trace: $stack");
      EasyLoading.dismiss();
      if (appStarted) return;
      runApp(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
            body: Center(
                child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
                'Could not start PetMatch AI. Check your connection and try again.',
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: () async {
                  await locator.reset();
                  await Hive.close();
                  main();
                },
                child: const Text('Try again')),
          ]),
        ))),
      ));
    },
  );
}

// New function with timeout wrapper
Future<void> configSettingsWithTimeout() async {
  try {
    // Set a total timeout of 20 seconds for all initialization
    await Future.wait([
      configSettings().timeout(Duration(seconds: 20)),
    ]).timeout(Duration(seconds: 25), onTimeout: () {
      print("⚠️ Overall configSettings timed out");
      throw TimeoutException('App configuration timed out');
    });
  } catch (e) {
    print("❌ configSettingsWithTimeout error: $e");
    rethrow;
  }
}

Future<void> registerLoader() async {
  EasyLoading.instance
    ..displayDuration = const Duration(milliseconds: 2000)
    ..indicatorWidget = const CupertinoActivityIndicator(
      radius: 16,
      color: Color(0xFF3E2723),
    )
    ..loadingStyle = EasyLoadingStyle.custom
    ..backgroundColor = Colors.transparent
    ..boxShadow = const <BoxShadow>[]
    ..radius = 0.0
    ..contentPadding = const EdgeInsets.all(16)
    ..indicatorColor = const Color(0xFF3E2723)
    ..textColor = const Color(0xFF3E2723)
    ..maskColor = const Color(0xFFFAF6F0).withOpacity(0.65)
    ..maskType = EasyLoadingMaskType.custom
    ..userInteractions = false
    ..dismissOnTap = false;
}

Future<void> configSettings() async {
  try {
    print("🔧 Starting configSettings...");

    // 1. Initialize PrefService (no dependencies)
    await locator<PrefService>().init();
    print("✅ PrefService initialized");

    // 2. Initialize LoggingService FIRST (needed by GlobalService)
    try {
      await locator<LoggingService>().init().timeout(Duration(seconds: 5));
      print("✅ LoggingService initialized");
    } catch (e) {
      print("⚠️ LoggingService init failed: $e");
    }

    // 3. Initialize GlobalService (depends on LoggingService)
    try {
      await locator<GlobalService>().init().timeout(
        Duration(seconds: 10),
        onTimeout: () {
          print("⚠️ GlobalService.init() timed out after 10 seconds");
          throw TimeoutException("GlobalService initialization timed out");
        },
      );
      print("✅ GlobalService initialized");
    } catch (e) {
      print("❌ GlobalService.init() failed: $e");
      print("⚠️ Continuing with default configuration");
    }

    // 4. Initialize NetworkService
    try {
      await locator<NetworkService>().init().timeout(Duration(seconds: 5));
      print("✅ NetworkService initialized");
    } catch (e) {
      print("⚠️ NetworkService init failed: $e");
    }

    // 5. Initialize ErrorReportingService
    try {
      await locator<IErrorReportingService>()
          .initErrors()
          .timeout(Duration(seconds: 5));
      print("✅ ErrorReportingService initialized");
    } catch (e) {
      print("⚠️ ErrorReportingService init failed: $e");
    }

    // 6. Initialize Hive
    if (!kIsWeb) {
      final appDocumentDirectory =
          await path_provider.getApplicationDocumentsDirectory();
      Hive.init("${appDocumentDirectory.path}/pet_adoption");
    }

    // 7. Initialize IHiveService
    try {
      await locator<IHiveService<User>>().init().timeout(Duration(seconds: 5));
      print("✅ IHiveService initialized");
    } catch (e) {
      print("⚠️ IHiveService init failed: $e");
      rethrow;
    }

    // 8. Initialize ImageProcessor
    try {
      await locator<ImageProcessor>().init().timeout(Duration(seconds: 5));
      print("✅ ImageProcessor initialized");
    } catch (e) {
      print("⚠️ ImageProcessor init failed: $e");
    }

    debugPrint("✅ All settings initialized, including Host URL");
  } catch (e, s) {
    print("❌ configSettings overall error: $e");
    print("Stack trace: $s");
    printError(error: e.toString(), stack: s.toString(), tag: tag);
    rethrow;
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: ProviderInjector.providers,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
        child: MaterialApp(
          title: 'PetMatch AI',
          debugShowCheckedModeBanner: false,
          theme: petTheme,
          builder: EasyLoading.init(),
          initialRoute: Routes.startup,
          navigatorKey: locator<NavigationService>().navigatorKey,
          navigatorObservers: [routeObserver],
          onGenerateRoute: RouteManager.generateRoute,
        ),
      ),
    );
  }
}
