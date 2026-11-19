import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/api_status.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/request_models/signup_request.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/http_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/services/pref_service.dart';
import 'package:petadoption/viewModel/admin_view_models/admin_view_model.dart';
import 'package:petadoption/viewModel/signup_view_model.dart';
import 'package:petadoption/viewModel/stray_view_model.dart';
import 'package:petadoption/views/admin_views/ngo_admin_view.dart';
import 'package:petadoption/views/signup.dart';
import 'package:petadoption/views/stray/stray_radar_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeHttpService extends HttpService {
  final Map<String, dynamic> responses = {};

  @override
  Future<http.Response> getData(String endpoint) async {
    if (responses.containsKey(endpoint)) {
      return http.Response(json.encode(responses[endpoint]), 200);
    }
    if (endpoint.contains('api/admin/ngos')) {
      return http.Response(
        json.encode({
          'success': true,
          'data': [
            {
              'user_id': 101,
              'name': 'Shelter Rep',
              'org_name': 'Animal Rescue Foundation',
              'registration_number': 'REG-12345',
              'email': 'arf@example.com',
              'phone_number': '03001234567',
              'verification_status': 'Pending',
              'verification_doc_url': '/uploads/cert.png',
            }
          ]
        }),
        200,
      );
    }
    if (endpoint.contains('api/strays')) {
      return http.Response(
        json.encode({
          'success': true,
          'data': [
            {
              'id': 1,
              'reporter_email': 'reporter@gmail.com',
              'species': 'Dog',
              'detected_breed': 'German Shepherd',
              'condition_severity': 'Injured',
              'description': 'Injured stray dog needs help',
              'latitude': 31.5204,
              'longitude': 74.3587,
              'status': 'Reported',
              'report_count': 1,
            }
          ]
        }),
        200,
      );
    }
    return http.Response(json.encode({'success': true, 'data': []}), 200);
  }

  @override
  Future<dynamic> patchData(String endpoint, Map<String, dynamic>? data) async {
    return http.Response(
      json.encode({
        'success': true,
        'data': {'verification_status': data?['status'] ?? 'Verified'}
      }),
      200,
    );
  }
}

class _StubApiService implements IAPIService {
  @override
  Future<ApiStatus> signUp(SignupRequest signup) async {
    return ApiStatus(errorCode: 'PA0004', data: {'user_id': 55});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDialogService implements IDialogService {
  String? lastToast;
  String? lastCustomDialog;

  @override
  void showBeautifulToast(String message) {
    lastToast = message;
  }

  @override
  Future<void> showCustomPetDialog(String message) async {
    lastCustomDialog = message;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeHttpService fakeHttp;
  late _StubApiService fakeApi;
  late _FakeDialogService fakeDialog;
  late GlobalService globalService;
  late NavigationService navService;
  late SignupViewModel signupVm;
  late StrayViewModel strayVm;
  late AdminViewModel adminVm;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    locator.reset();
    fakeHttp = _FakeHttpService();
    fakeApi = _StubApiService();
    fakeDialog = _FakeDialogService();
    globalService = GlobalService();
    navService = NavigationService();
    signupVm = SignupViewModel();
    strayVm = StrayViewModel();
    adminVm = AdminViewModel();

    locator.registerSingleton<HttpService>(fakeHttp);
    locator.registerSingleton<IDialogService>(fakeDialog);
    locator.registerSingleton<GlobalService>(globalService);
    locator.registerSingleton<NavigationService>(navService);
    final pref = PrefService();
    await pref.init();
    locator.registerSingleton<PrefService>(pref);
    locator.registerSingleton<IAPIService>(fakeApi);
    locator.registerSingleton<SignupViewModel>(signupVm);
    locator.registerSingleton<StrayViewModel>(strayVm);
    locator.registerSingleton<AdminViewModel>(adminVm);
  });

  tearDown(() {
    locator.reset();
  });

  testWidgets('Signup page: Toggle switches between Individual User and Animal Shelter/NGO',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider<SignupViewModel>.value(
          value: signupVm,
          child: SignupPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Initial State: Individual User is selected
    expect(find.text('Individual User'), findsOneWidget);
    expect(find.text('Animal Shelter / NGO'), findsOneWidget);
    expect(find.text('What You Are Select The Role?'), findsOneWidget);
    expect(find.text('Shelter Name'), findsNothing);
    expect(find.text('Registration Number'), findsNothing);
    expect(find.text('Choose Certificate Photo'), findsNothing);

    // 2. Tap on "Animal Shelter / NGO"
    await tester.tap(find.text('Animal Shelter / NGO'));
    await tester.pumpAndSettle();

    // 3. NGO fields must be visible
    expect(find.text('Shelter Name'), findsOneWidget);
    expect(find.text('Registration Number'), findsOneWidget);
    expect(find.text('Choose Certificate Photo'), findsOneWidget);
    expect(find.text('Register Shelter'), findsOneWidget);
    expect(find.text('What You Are Select The Role?'), findsNothing);

    // 4. Tap back on "Individual User"
    await tester.tap(find.text('Individual User'));
    await tester.pumpAndSettle();

    // 5. Back to Individual mode
    expect(find.text('What You Are Select The Role?'), findsOneWidget);
    expect(find.text('Shelter Name'), findsNothing);
    expect(find.text('Registration Number'), findsNothing);
  });

  testWidgets('Stray Radar: Unapproved NGO sees "Pending Shelter Verification" banner',
      (WidgetTester tester) async {
    // Setup unapproved NGO user
    final ngoUser = User(
      userId: '201',
      name: 'Paws Shelter',
      email: 'paws@example.com',
      role: 'ngo',
      verificationStatus: 'Pending',
      orgName: 'Paws Shelter',
    );
    globalService.setuser(ngoUser);

    await tester.pumpWidget(
      MaterialApp(
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider<StrayViewModel>.value(value: strayVm),
          ],
          child: const StrayRadarScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    // Top banner for unapproved NGO
    expect(find.textContaining('Pending Shelter Verification'), findsWidgets);
    // Claim Rescue button must NOT be shown to unapproved NGO
    expect(find.widgetWithText(ElevatedButton, 'Claim Rescue'), findsNothing);
  });

  testWidgets('Stray Radar: Verified NGO sees "Claim Rescue" button',
      (WidgetTester tester) async {
    // Setup verified NGO user
    final verifiedNgo = User(
      userId: '202',
      name: 'Hope Shelter',
      email: 'hope@example.com',
      role: 'ngo',
      verificationStatus: 'Verified',
      orgName: 'Hope Shelter',
    );
    globalService.setuser(verifiedNgo);

    await tester.pumpWidget(
      MaterialApp(
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider<StrayViewModel>.value(value: strayVm),
          ],
          child: const StrayRadarScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    // Top pending banner must NOT be shown
    expect(find.textContaining('Pending Shelter Verification: Your shelter registration'), findsNothing);
    // Claim Rescue button must be shown
    expect(find.widgetWithText(ElevatedButton, 'Claim Rescue'), findsOneWidget);
  });

  testWidgets('Stray Radar: Standard Individual User does not see Claim Rescue button',
      (WidgetTester tester) async {
    // Setup standard user
    final standardUser = User(
      userId: '301',
      name: 'John Doe',
      email: 'john@example.com',
      role: 'Adopter',
      verificationStatus: 'Not Required',
    );
    globalService.setuser(standardUser);

    await tester.pumpWidget(
      MaterialApp(
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider<StrayViewModel>.value(value: strayVm),
          ],
          child: const StrayRadarScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    // Standard user should not see Claim Rescue button
    expect(find.widgetWithText(ElevatedButton, 'Claim Rescue'), findsNothing);
    expect(find.text('Status: Waiting for Rescuer'), findsOneWidget);
  });

  testWidgets('Admin NGO Approvals View: renders shelter card with approve/reject buttons',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: NgoAdminView(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('NGO & Shelter Approvals'), findsOneWidget);
    expect(find.text('Animal Rescue Foundation'), findsOneWidget);
    expect(find.textContaining('REG-12345'), findsOneWidget);
    expect(find.text('Pending'), findsWidgets);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
  });
}
