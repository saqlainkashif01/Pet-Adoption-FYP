import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:petadoption/helpers/identity_verification_helper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/api_status.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/message.dart';
import 'package:petadoption/models/request_models/delete_user.dart';
import 'package:petadoption/models/request_models/receiver_model.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/user_verification.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/admin_view_models/secureMeetup_admin_view_model.dart';
import 'package:petadoption/viewModel/favourite_viewmodel.dart';
import 'package:petadoption/viewModel/message_view_model.dart';
import 'package:petadoption/viewModel/profile_view_model.dart';
import 'package:petadoption/views/profile_page.dart';
import 'package:petadoption/viewModel/pet_view_model.dart';
import 'package:petadoption/views/pet_page.dart';
import 'package:petadoption/services/pref_service.dart';
import 'package:petadoption/viewModel/startup_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockApiService implements IAPIService {
  String verificationStatus = 'Pending';
  bool hasVerification = true;

  @override
  Future<ApiStatus> getUserVerificationByUserId(UserVerification user) async {
    if (!hasVerification) {
      return ApiStatus(errorCode: 'PA0006', statusCode: 404, data: {'message': 'Not found'});
    }
    return ApiStatus(
      errorCode: 'PA0004',
      statusCode: 200,
      data: {
        'verification_id': 1,
        'user_id': user.userId,
        'verification_status': verificationStatus,
        'address': 'Lahore, Pakistan',
      },
    );
  }

  @override
  Future<ApiStatus> getProfile(SingleUser user) async {
    return ApiStatus(
      errorCode: 'PA0004',
      statusCode: 200,
      data: {
        'user_id': user.userId,
        'name': 'Test User',
        'location': 'Lahore',
        'is_active': true,
        'verification_status': verificationStatus,
      },
    );
  }

  @override
  Future<ApiStatus> userInfoById(SingleUser user) async {
    return ApiStatus(
      errorCode: 'PA0004',
      statusCode: 200,
      data: {
        'user_id': user.userId,
        'name': 'Test User',
        'email': 'user@example.com',
        'role': 'Donor',
      },
    );
  }

  @override
  Future<ApiStatus> getMeetupsByUserId(Meetup meetup) async =>
      ApiStatus(errorCode: 'PA0004', statusCode: 200, data: []);

  @override
  Future<ApiStatus> getPetByUserId(SingleUser user) async =>
      ApiStatus(errorCode: 'PA0004', statusCode: 200, data: []);

  @override
  Future<ApiStatus> getAnimalType() async =>
      ApiStatus(errorCode: 'PA0004', statusCode: 200, data: []);

  @override
  Future<ApiStatus> getAnimalBreed(dynamic breed) async =>
      ApiStatus(errorCode: 'PA0004', statusCode: 200, data: []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockDialogService implements IDialogService {
  String? lastCustomMessage;
  Message? lastAlertMessage;
  bool alertDialogResult = true;

  @override
  Future<bool> showCustomPetDialog(String message) async {
    lastCustomMessage = message;
    return true;
  }

  @override
  Future<bool> showAlertDialog(Message message) async {
    lastAlertMessage = message;
    return alertDialogResult;
  }

  @override
  void showBeautifulToast(String value) {
    lastCustomMessage = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockNavigationService implements NavigationService {
  String? pushedRoute;
  dynamic pushedData;
  bool modalOpened = false;

  @override
  Future<dynamic> pushNamed(String routeName, {dynamic data, TransitionType? args}) async {
    pushedRoute = routeName;
    pushedData = data;
    return true;
  }

  @override
  Future<dynamic> openModalBottomSheet(String path, dynamic data) async {
    modalOpened = true;
    pushedRoute = path;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockApiService mockApi;
  late MockDialogService mockDialog;
  late MockNavigationService mockNav;
  late GlobalService globalService;

  setUp(() async {
    locator.reset();
    SharedPreferences.setMockInitialValues({});
    final prefService = PrefService();
    await prefService.init();
    mockApi = MockApiService();
    mockDialog = MockDialogService();
    mockNav = MockNavigationService();
    globalService = GlobalService();

    final user = User(
      userId: '42',
      email: 'donor@example.com',
      name: 'Test Donor',
      role: 'Donor',
    );
    globalService.setuser(user);

    locator.registerSingleton<IAPIService>(mockApi);
    locator.registerSingleton<IDialogService>(mockDialog);
    locator.registerSingleton<NavigationService>(mockNav);
    locator.registerSingleton<GlobalService>(globalService);
    locator.registerSingleton<PrefService>(prefService);
    locator.registerSingleton<StartupViewModel>(StartupViewModel());
    locator.registerLazySingleton<SecureMeetupAdminViewModel>(() => SecureMeetupAdminViewModel());
  });

  group('IdentityVerificationHelper Unit Tests', () {
    test('normalizes statuses correctly', () {
      expect(IdentityVerificationHelper.normalizeStatus('Approved'), 'verified');
      expect(IdentityVerificationHelper.normalizeStatus('verified'), 'verified');
      expect(IdentityVerificationHelper.normalizeStatus('valid'), 'verified');
      expect(IdentityVerificationHelper.normalizeStatus('done'), 'verified');
      expect(IdentityVerificationHelper.normalizeStatus('Pending'), 'pending');
      expect(IdentityVerificationHelper.normalizeStatus('pending'), 'pending');
      expect(IdentityVerificationHelper.normalizeStatus('Rejected'), 'rejected');
      expect(IdentityVerificationHelper.normalizeStatus('rejected'), 'rejected');
      expect(IdentityVerificationHelper.normalizeStatus(''), 'unverified');
      expect(IdentityVerificationHelper.normalizeStatus(null), 'unverified');
      expect(IdentityVerificationHelper.normalizeStatus('random'), 'unverified');
    });

    test('isVerified recognizes all valid approved variants', () {
      expect(IdentityVerificationHelper.isVerified('Approved'), isTrue);
      expect(IdentityVerificationHelper.isVerified('verified'), isTrue);
      expect(IdentityVerificationHelper.isVerified('Pending'), isFalse);
      expect(IdentityVerificationHelper.isVerified('Rejected'), isFalse);
      expect(IdentityVerificationHelper.isVerified(''), isFalse);
      expect(IdentityVerificationHelper.isVerified(null), isFalse);
    });

    test('formatStatusLabel and getStatusColor return appropriate displays', () {
      expect(IdentityVerificationHelper.formatStatusLabel('verified'), 'Verified');
      expect(IdentityVerificationHelper.formatStatusLabel('pending'), 'Pending Review');
      expect(IdentityVerificationHelper.formatStatusLabel('rejected'), 'Rejected');
      expect(IdentityVerificationHelper.formatStatusLabel('unverified'), 'Unverified');

      expect(IdentityVerificationHelper.getStatusColor('verified'), Colors.green.shade700);
      expect(IdentityVerificationHelper.getStatusColor('pending'), Colors.orange.shade800);
      expect(IdentityVerificationHelper.getStatusColor('rejected'), Colors.red.shade700);
      expect(IdentityVerificationHelper.getStatusColor('unverified'), Colors.grey.shade600);
    });

    test('fetches unified status through api service', () async {
      mockApi.verificationStatus = 'Approved';
      final status1 = await IdentityVerificationHelper.fetchUnifiedStatus('42', mockApi);
      expect(status1, 'verified');

      mockApi.verificationStatus = 'Pending';
      final status2 = await IdentityVerificationHelper.fetchUnifiedStatus('42', mockApi);
      expect(status2, 'pending');

      mockApi.hasVerification = false;
      final status3 = await IdentityVerificationHelper.fetchUnifiedStatus('42', mockApi);
      expect(status3, 'unverified');
    });
  });

  group('Donor Meetup Scheduling Gate Tests', () {
    test('verified donor proceeds directly without dialog', () async {
      mockApi.verificationStatus = 'Approved';

      final canProceed = await IdentityVerificationHelper.checkDonorMeetupGate(
        userId: '42',
        apiService: mockApi,
        dialogService: mockDialog,
        navigationService: mockNav,
      );

      expect(canProceed, isTrue);
      expect(mockDialog.lastAlertMessage, isNull);
      expect(mockDialog.lastCustomMessage, isNull);
      expect(mockNav.pushedRoute, isNull);
    });

    test('pending donor gets review notice and is blocked', () async {
      mockApi.verificationStatus = 'Pending';

      final canProceed = await IdentityVerificationHelper.checkDonorMeetupGate(
        userId: '42',
        apiService: mockApi,
        dialogService: mockDialog,
        navigationService: mockNav,
      );

      expect(canProceed, isFalse);
      expect(mockDialog.lastCustomMessage, contains('currently under Admin review'));
      expect(mockDialog.lastAlertMessage, isNull);
      expect(mockNav.pushedRoute, isNull);
    });

    test('unverified donor sees clean dialog with Verify Identity button that navigates to userverification', () async {
      mockApi.hasVerification = false;
      mockDialog.alertDialogResult = true;

      final canProceed = await IdentityVerificationHelper.checkDonorMeetupGate(
        userId: '42',
        apiService: mockApi,
        dialogService: mockDialog,
        navigationService: mockNav,
      );

      expect(canProceed, isFalse);
      expect(mockDialog.lastAlertMessage, isNotNull);
      expect(mockDialog.lastAlertMessage!.description, contains('Please verify your identity once before scheduling'));
      expect(mockDialog.lastAlertMessage!.description, contains("won't need to verify again when switching between Donor and Adopter modes"));
      expect(mockDialog.lastAlertMessage!.okText, 'Verify Identity');
      expect(mockNav.pushedRoute, Routes.userverification);
    });

    test('rejected donor sees explanation and can navigate to verify identity', () async {
      mockApi.hasVerification = true;
      mockApi.verificationStatus = 'Rejected';
      mockDialog.alertDialogResult = true;

      final canProceed = await IdentityVerificationHelper.checkDonorMeetupGate(
        userId: '42',
        apiService: mockApi,
        dialogService: mockDialog,
        navigationService: mockNav,
      );

      expect(canProceed, isFalse);
      expect(mockDialog.lastAlertMessage, isNotNull);
      expect(mockDialog.lastAlertMessage!.description, contains('Please verify your identity once before scheduling'));
      expect(mockNav.pushedRoute, Routes.userverification);
    });
  });

  group('Profile Screen Unified Verification Status Tests', () {
    testWidgets('Profile screen displays Identity Verification card in Donor mode with status badge', (tester) async {
      mockApi.verificationStatus = 'Approved';
      final profileVm = ProfileViewModel();
      await profileVm.getUser();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ProfileViewModel>.value(value: profileVm),
            ChangeNotifierProvider<FavouriteViewmodel>.value(value: FavouriteViewmodel()),
          ],
          child: const MaterialApp(home: ProfilePage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Identity Verification'), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);

      // Tap card navigates to userverification
      await tester.ensureVisible(find.text('Identity Verification'));
      await tester.tap(find.text('Identity Verification'));
      await tester.pumpAndSettle();
      expect(mockNav.pushedRoute, Routes.userverification);
    });

    testWidgets('Verified status is automatically preserved when switching between Donor and Adopter modes', (tester) async {
      mockApi.verificationStatus = 'Approved';
      final profileVm = ProfileViewModel();
      await profileVm.getUser();

      expect(profileVm.unifiedVerificationStatus, 'verified');

      // Switch to Adopter mode
      globalService.setActiveRole('Adopter');
      profileVm.notifyListeners();
      expect(profileVm.userRole, 'Adopter');
      expect(profileVm.unifiedVerificationStatus, 'verified');

      // Switch back to Donor mode
      globalService.setActiveRole('Donor');
      profileVm.notifyListeners();
      expect(profileVm.userRole, 'Donor');
      expect(profileVm.unifiedVerificationStatus, 'verified');
    });

    testWidgets('Profile screen displays Identity Verification card in Adopter mode as well', (tester) async {
      globalService.setActiveRole('Adopter');
      mockApi.verificationStatus = 'Pending';
      final profileVm = ProfileViewModel();
      await profileVm.getUser();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ProfileViewModel>.value(value: profileVm),
            ChangeNotifierProvider<FavouriteViewmodel>.value(value: FavouriteViewmodel()),
          ],
          child: const MaterialApp(home: ProfilePage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Identity Verification'), findsOneWidget);
      expect(find.text('Pending Review'), findsOneWidget);
    });
  });

  group('MessageViewModel Meetup Scheduling Gate Tests', () {
    test('Donor addmeetupModal gates unverified donor behind verification dialog', () async {
      mockApi.hasVerification = false;
      mockDialog.alertDialogResult = true;

      final messageVm = MessageViewModel();
      messageVm.user = globalService.getuser();
      messageVm.reciverInfo = ReceiverModel(userId: '99', name: 'Adopter Bob');

      await messageVm.addmeetupModal();

      expect(mockNav.modalOpened, isFalse);
      expect(mockDialog.lastAlertMessage, isNotNull);
      expect(mockDialog.lastAlertMessage!.okText, 'Verify Identity');
      expect(mockNav.pushedRoute, Routes.userverification);
    });

    test('Donor addmeetupModal allows verified donor to proceed to meetup modal', () async {
      mockApi.verificationStatus = 'Approved';
      mockApi.hasVerification = true;

      final messageVm = MessageViewModel();
      messageVm.user = globalService.getuser();
      messageVm.reciverInfo = ReceiverModel(userId: '99', name: 'Adopter Bob');

      await messageVm.addmeetupModal();

      expect(mockNav.modalOpened, isTrue);
      expect(mockNav.pushedRoute, Routes.meetup_modal);
    });
  });

  group('IdentityVerificationHelper Pet Listing Gate Dialog Tests', () {
    testWidgets('unverified donor sees dialog with Complete Profile Verification and Complete Verification button', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => IdentityVerificationHelper.showDonorPetVerificationDialog(
                context: context,
                status: 'unverified',
                navigationService: mockNav,
                userId: '42',
              ),
              child: const Text('Check Gate'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Check Gate'));
      await tester.pumpAndSettle();

      expect(find.text(IdentityVerificationHelper.petListingUnverifiedTitle), findsOneWidget);
      expect(find.text(IdentityVerificationHelper.petListingUnverifiedMessage), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, IdentityVerificationHelper.petListingUnverifiedAction), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, IdentityVerificationHelper.petListingUnverifiedAction));
      await tester.pumpAndSettle();
      expect(mockNav.pushedRoute, Routes.userverification);
    });

    testWidgets('rejected donor also sees Complete Profile Verification dialog and can navigate to verify', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => IdentityVerificationHelper.showDonorPetVerificationDialog(
                context: context,
                status: 'rejected',
                navigationService: mockNav,
                userId: '42',
              ),
              child: const Text('Check Gate'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Check Gate'));
      await tester.pumpAndSettle();

      expect(find.text(IdentityVerificationHelper.petListingUnverifiedTitle), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, IdentityVerificationHelper.petListingUnverifiedAction), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, IdentityVerificationHelper.petListingUnverifiedAction));
      await tester.pumpAndSettle();
      expect(mockNav.pushedRoute, Routes.userverification);
    });

    testWidgets('pending donor sees Verification Under Review dialog and no Complete Verification button', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => IdentityVerificationHelper.showDonorPetVerificationDialog(
                context: context,
                status: 'pending',
                navigationService: mockNav,
                userId: '42',
              ),
              child: const Text('Check Gate'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Check Gate'));
      await tester.pumpAndSettle();

      expect(find.text(IdentityVerificationHelper.petListingPendingTitle), findsOneWidget);
      expect(find.text(IdentityVerificationHelper.petListingPendingMessage), findsOneWidget);
      expect(find.text('OK'), findsOneWidget);
      expect(find.text(IdentityVerificationHelper.petListingUnverifiedAction), findsNothing);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(mockNav.pushedRoute, isNull);
    });

    testWidgets('verified donor proceeds directly without dialog', (tester) async {
      bool? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await IdentityVerificationHelper.showDonorPetVerificationDialog(
                  context: context,
                  status: 'verified',
                  navigationService: mockNav,
                  userId: '42',
                );
              },
              child: const Text('Check Gate'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Check Gate'));
      await tester.pumpAndSettle();

      expect(result, isTrue);
      expect(find.byType(AlertDialog), findsNothing);
      expect(mockNav.pushedRoute, isNull);
    });
  });

  group('PetViewModel Verification Guardrails Tests', () {
    test('unverified donor savePetImagePath and addPet are blocked', () async {
      final petVm = PetViewModel();
      petVm.setUnifiedVerificationStatus('unverified');

      expect(petVm.isVerificationVerified, isFalse);
      expect(petVm.isVerificationPending, isFalse);

      final saveErr = await petVm.savePetImagePath();
      expect(saveErr, IdentityVerificationHelper.petListingUnverifiedMessage);

      final addResult = await petVm.addPet('Fido', 2, 'Good dog');
      expect(addResult.success, isFalse);
      expect(addResult.message, IdentityVerificationHelper.petListingUnverifiedMessage);
    });

    test('pending donor addPet is blocked with review message', () async {
      final petVm = PetViewModel();
      petVm.setUnifiedVerificationStatus('pending');

      expect(petVm.isVerificationVerified, isFalse);
      expect(petVm.isVerificationPending, isTrue);

      final addResult = await petVm.addPet('Fido', 2, 'Good dog');
      expect(addResult.success, isFalse);
      expect(addResult.message, IdentityVerificationHelper.petListingPendingMessage);
    });

    test('checkUnifiedVerificationStatus fetches from apiService correctly', () async {
      final petVm = PetViewModel();
      mockApi.verificationStatus = 'Approved';
      final status = await petVm.checkUnifiedVerificationStatus();
      expect(status, 'verified');
      expect(petVm.isVerificationVerified, isTrue);

      mockApi.verificationStatus = 'Pending';
      final pendingStatus = await petVm.checkUnifiedVerificationStatus();
      expect(pendingStatus, 'pending');
      expect(petVm.isVerificationPending, isTrue);
    });
  });

  group('PetPage Add/List Pet Verification UI Tests', () {
    testWidgets('unverified donor opening PetPage sees Complete Profile Verification banner and can tap Complete Verification', (tester) async {
      mockApi.hasVerification = false;
      final petVm = PetViewModel();
      petVm.setUnifiedVerificationStatus('unverified');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PetViewModel>.value(value: petVm),
          ],
          child: const MaterialApp(home: PetPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pet_verification_banner')), findsOneWidget);
      expect(find.text(IdentityVerificationHelper.petListingUnverifiedTitle), findsOneWidget);
      expect(find.text(IdentityVerificationHelper.petListingUnverifiedMessage), findsOneWidget);
      expect(find.byKey(const Key('banner_complete_verification_btn')), findsOneWidget);

      await tester.tap(find.byKey(const Key('banner_complete_verification_btn')));
      await tester.pumpAndSettle();
      expect(mockNav.pushedRoute, Routes.userverification);
    });

    testWidgets('pending donor opening PetPage sees Verification Under Review banner without action button', (tester) async {
      mockApi.verificationStatus = 'Pending';
      final petVm = PetViewModel();
      petVm.setUnifiedVerificationStatus('pending');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PetViewModel>.value(value: petVm),
          ],
          child: const MaterialApp(home: PetPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pet_verification_banner')), findsOneWidget);
      expect(find.text(IdentityVerificationHelper.petListingPendingTitle), findsOneWidget);
      expect(find.text(IdentityVerificationHelper.petListingPendingMessage), findsOneWidget);
      expect(find.byKey(const Key('banner_complete_verification_btn')), findsNothing);
    });

    testWidgets('verified donor opening PetPage does not display verification banner', (tester) async {
      mockApi.verificationStatus = 'Approved';
      final petVm = PetViewModel();
      petVm.setUnifiedVerificationStatus('verified');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PetViewModel>.value(value: petVm),
          ],
          child: const MaterialApp(home: PetPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pet_verification_banner')), findsNothing);
      expect(find.text(IdentityVerificationHelper.petListingUnverifiedTitle), findsNothing);
      expect(find.text(IdentityVerificationHelper.petListingPendingTitle), findsNothing);
    });

    testWidgets('unverified donor tapping Choose photo button shows dialog and blocks photo upload', (tester) async {
      mockApi.hasVerification = false;
      final petVm = PetViewModel();
      petVm.setUnifiedVerificationStatus('unverified');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PetViewModel>.value(value: petVm),
          ],
          child: const MaterialApp(home: PetPage()),
        ),
      );
      await tester.pumpAndSettle();

      // Tap "Choose photo & check breed"
      await tester.tap(find.text('Choose photo & check breed'));
      await tester.pumpAndSettle();

      // Dialog appears
      expect(find.byKey(const Key('pet_verification_dialog')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('pet_verification_dialog')), matching: find.text(IdentityVerificationHelper.petListingUnverifiedTitle)), findsOneWidget);

      // Tap Complete Verification in dialog
      await tester.tap(find.byKey(const Key('dialog_complete_verification_btn')));
      await tester.pumpAndSettle();
      expect(mockNav.pushedRoute, Routes.userverification);
    });

    testWidgets('verified donor tapping photo upload opens modal bottom sheet with Camera and Gallery options', (tester) async {
      mockApi.verificationStatus = 'Approved';
      final petVm = PetViewModel();
      petVm.setUnifiedVerificationStatus('verified');

      ImageSource? selectedSource;
      petVm.pickImageOverride = (source) async {
        selectedSource = source;
        return null;
      };

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PetViewModel>.value(value: petVm),
          ],
          child: const MaterialApp(home: PetPage()),
        ),
      );
      await tester.pumpAndSettle();

      // Tap "Choose photo & check breed"
      await tester.tap(find.text('Choose photo & check breed'));
      await tester.pumpAndSettle();

      // Modal bottom sheet appears
      expect(find.text('Upload Photo'), findsOneWidget);
      expect(find.text('Take Photo (Camera)'), findsOneWidget);
      expect(find.text('Choose from Gallery'), findsOneWidget);

      // Tap Take Photo (Camera)
      await tester.tap(find.text('Take Photo (Camera)'));
      await tester.pumpAndSettle();

      expect(selectedSource, ImageSource.camera);
    });

    testWidgets('verified donor choosing camera with PlatformException displays clean snackbar', (tester) async {
      mockApi.verificationStatus = 'Approved';
      final petVm = PetViewModel();
      petVm.setUnifiedVerificationStatus('verified');

      petVm.pickImageOverride = (source) async {
        throw PlatformException(code: 'camera_access_denied', message: 'No camera hardware found');
      };

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PetViewModel>.value(value: petVm),
          ],
          child: const MaterialApp(home: PetPage()),
        ),
      );
      await tester.pumpAndSettle();

      // Tap "Choose photo & check breed"
      await tester.tap(find.text('Choose photo & check breed'));
      await tester.pumpAndSettle();

      // Tap Take Photo (Camera)
      await tester.tap(find.text('Take Photo (Camera)'));
      await tester.pumpAndSettle();

      // Snackbar appears with clean error
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('Camera is not available on this device: No camera hardware found'), findsOneWidget);
    });
  });
}
