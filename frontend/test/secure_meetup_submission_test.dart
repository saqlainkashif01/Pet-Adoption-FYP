import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/api_status.dart';
import 'package:petadoption/models/message.dart';
import 'package:petadoption/models/request_models/proof_image.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/secure_meetup.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/admin_view_models/secureMeetup_admin_view_model.dart';
import 'package:petadoption/viewModel/profile_view_model.dart';
import 'package:petadoption/views/modals/admin_modals/secure_edit_modal.dart';
import 'package:provider/provider.dart';

class MockDialogService implements IDialogService {
  String? lastAlertTitle;
  String? lastAlertDescription;
  String? lastSuccessText;
  String? lastErrorData;

  @override
  Future<bool> showAlert(Message message) async {
    lastAlertTitle = message.title;
    lastAlertDescription = message.description;
    return true;
  }

  @override
  Future<bool> showAlertDialog(Message message) async => true;

  @override
  Future<bool> showApiError(dynamic data) async {
    lastErrorData = data?.toString();
    return true;
  }

  @override
  Future<void> showCustomPetDialog(String messageText) async {
    lastSuccessText = messageText;
  }

  @override
  Future<DateTime?> showDateTimePicker({DateTime? initialDateTime, bool barrierDismissible = false}) async => null;

  @override
  Future<int> showSelect(Message message) async => 0;

  @override
  Future<void> showSuccess({String text = 'Success'}) async {
    lastSuccessText = text;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockApiService implements IAPIService {
  bool updateSecureCalled = false;
  bool uploadImagesCalled = false;
  SecureMeetup? lastUpdatedSecure;
  ProofImages? lastUploadedImages;

  @override
  Future<ApiStatus> updateSecureMeetup(SecureMeetup secure) async {
    updateSecureCalled = true;
    lastUpdatedSecure = secure;
    return ApiStatus(
      errorCode: "PA0004",
      statusCode: 200,
      data: {
        'secure_meetup_id': '101',
        'meetup_id': secure.meetupId,
        'phone_number': secure.phoneNumber,
        'current_address': secure.currentAddress,
        'approval': 'Pending',
      },
    );
  }

  @override
  Future<ApiStatus> uploadSecureMeetupImages(ProofImages image) async {
    uploadImagesCalled = true;
    lastUploadedImages = image;
    return ApiStatus(
      errorCode: "PA0004",
      statusCode: 200,
      data: {
        'secure_meetup_id': '101',
        'meetup_id': image.meetupId,
        'proof_pic_url': '/uploads/proof.jpg',
        'adopter_id_front_url': '/uploads/front.jpg',
        'adopter_id_back_url': '/uploads/back.jpg',
      },
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockDialogService mockDialog;
  late MockApiService mockApi;
  late SecureMeetupAdminViewModel viewModel;

  setUp(() {
    locator.reset();
    mockDialog = MockDialogService();
    mockApi = MockApiService();

    locator.registerLazySingleton<IDialogService>(() => mockDialog);
    locator.registerLazySingleton<IAPIService>(() => mockApi);
    locator.registerLazySingleton<NavigationService>(() => NavigationService());

    final globalService = GlobalService();
    globalService.setuser(User(userId: 'user_1', role: 'Adopter', email: 'adopter@test.com'));
    locator.registerLazySingleton<GlobalService>(() => globalService);

    final profileViewModel = ProfileViewModel();
    locator.registerLazySingleton<ProfileViewModel>(() => profileViewModel);

    viewModel = SecureMeetupAdminViewModel();
    locator.registerLazySingleton<SecureMeetupAdminViewModel>(() => viewModel);
  });

  tearDown(() {
    locator.reset();
  });

  testWidgets('SecureEdit shows validation dialog when required photos and fields are missing', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final meetup = SecureMeetup(
      meetupId: 'meetup_123',
      submittedBy: 'user_1',
    );
    meetup.meetupinfo = Meetup(meetupId: 'meetup_123', adopterId: 'user_1', donorId: 'user_2');

    await tester.pumpWidget(
      MaterialApp(
        builder: EasyLoading.init(),
        home: ChangeNotifierProvider<SecureMeetupAdminViewModel>.value(
          value: viewModel,
          child: SecureEdit(meetup: meetup),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify initial inputs are present
    expect(find.text('Update Status'), findsOneWidget);

    // Scroll to Update Status and tap it
    await tester.ensureVisible(find.text('Update Status'));
    await tester.tap(find.text('Update Status'));
    await tester.pumpAndSettle();

    // Verification dialog should have been shown with missing items
    expect(mockDialog.lastAlertTitle, 'Required Information Missing');
    expect(mockDialog.lastAlertDescription, contains('Proof Picture'));
    expect(mockDialog.lastAlertDescription, contains('Adopter Front CNIC Card'));
    expect(mockDialog.lastAlertDescription, contains('Adopter Back CNIC Card'));
    expect(mockDialog.lastAlertDescription, contains('Current Address'));
    expect(mockDialog.lastAlertDescription, contains('Phone Number'));
    expect(mockApi.updateSecureCalled, isFalse);
  });

  testWidgets('SecureEdit validates successfully when photos and text fields are provided', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final meetup = SecureMeetup(
      meetupId: 'meetup_123',
      submittedBy: 'user_1',
      proofPicUrl: '/uploads/existing_proof.jpg',
      adopterIdFrontUrl: '/uploads/existing_front.jpg',
      adopterIdBackUrl: '/uploads/existing_back.jpg',
      currentAddress: '123 Main St',
      phoneNumber: '03001234567',
    );
    meetup.meetupinfo = Meetup(meetupId: 'meetup_123', adopterId: 'user_1', donorId: 'user_2');

    await tester.pumpWidget(
      MaterialApp(
        builder: EasyLoading.init(),
        home: ChangeNotifierProvider<SecureMeetupAdminViewModel>.value(
          value: viewModel,
          child: SecureEdit(meetup: meetup),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Scroll to Update Status and tap it
    await tester.ensureVisible(find.text('Update Status'));
    await tester.tap(find.text('Update Status'));
    await tester.pumpAndSettle();

    // Should have called updateSecureMeetup and shown success dialog
    expect(mockApi.updateSecureCalled, isTrue);
    expect(mockDialog.lastSuccessText, 'Secure meetup details submitted successfully.');
  });
}
