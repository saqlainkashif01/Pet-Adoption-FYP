import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/request_models/application_model.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/application_view_model.dart';
import 'package:petadoption/views/application_page.dart';
import 'package:provider/provider.dart';

class MockDialogService implements IDialogService {
  String? lastCustomPetDialogMessage;

  @override
  Future<void> showCustomPetDialog(String messageText) async {
    lastCustomPetDialogMessage = messageText;
  }

  @override
  void showBeautifulToast(String message) {}

  @override
  Future<bool> showApiError(dynamic error) async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockApiService extends Fake implements IAPIService {}

class MockNavigationService extends Fake implements NavigationService {
  bool popped = false;
  @override
  Future<dynamic> pop() async {
    popped = true;
  }
}

class TestAppViewModel extends ApplicationViewModel {
  final bool isAdminUser;
  TestAppViewModel({this.isAdminUser = false});

  @override
  bool isAdmin() => isAdminUser;

  @override
  Future<ApplicationModel?> addApplication(ApplicationModel application) async {
    application.applicationId = 'new_app_1';
    application.verificationStatus = 'Pending';
    return application;
  }

  @override
  Future<ApplicationModel?> updateApplication(
      ApplicationModel application) async {
    application.verificationStatus = application.verificationStatus ?? 'Pending';
    return application;
  }
}

void main() {
  setUp(() {
    locator.reset();
    locator.registerSingleton<NavigationService>(MockNavigationService());
    locator.registerSingleton<IDialogService>(MockDialogService());
    locator.registerSingleton<IAPIService>(MockApiService());
    locator.registerSingleton<GlobalService>(GlobalService());
  });

  tearDown(() {
    locator.reset();
  });

  Widget buildTestWidget({
    required Meetup meetup,
    bool isAdmin = false,
  }) {
    final vm = TestAppViewModel(isAdminUser: isAdmin);
    return ChangeNotifierProvider<ApplicationViewModel>.value(
      value: vm,
      child: MaterialApp(
        home: ApplicationPage(meet: meetup),
      ),
    );
  }

  testWidgets('renders redesigned header, title, mascot, and input labels',
      (tester) async {
    final meetup = Meetup(
      meetupId: 'm1',
      adopterId: 'u1',
      donorId: 'u2',
      adopterEmail: 'adopter@test.com',
      donorEmail: 'donor@test.com',
      petName: 'Bella',
    );

    await tester.pumpWidget(buildTestWidget(meetup: meetup));

    // Pomeranian mascot
    expect(find.byType(Image), findsWidgets);

    // Title area
    expect(find.text('Adoption Application'), findsOneWidget);
    expect(find.text('Formal adoption request details'), findsOneWidget);

    // Back button
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);

    // Form labels
    expect(find.text('Adopter Email'), findsWidgets);
    expect(find.text('Donor Email'), findsWidgets);
    expect(find.text('Pet Name'), findsWidgets);
    expect(find.text('Profession'), findsOneWidget);
    expect(find.text('Reason for application'), findsOneWidget);

    // Unsubmitted action button
    expect(find.text('Submit Application'), findsOneWidget);
  });

  testWidgets('pending application shows amber badge and disabled awaiting review button',
      (tester) async {
    final meetup = Meetup(
      meetupId: 'm1',
      adopterId: 'u1',
      donorId: 'u2',
      adopterEmail: 'adopter@test.com',
      donorEmail: 'donor@test.com',
      petName: 'Bella',
    );
    meetup.application = ApplicationModel(
      applicationId: 'app_pending',
      meetupId: 'm1',
      userId: 'u1',
      profession: 'Designer',
      reason: 'Loving home',
      verificationStatus: 'Pending',
    );

    await tester.pumpWidget(buildTestWidget(meetup: meetup));

    // Amber badge
    expect(find.text('Pending Admin Review'), findsOneWidget);

    // Disabled button
    final buttonFinder = find.widgetWithText(ElevatedButton, 'Submitted — Awaiting Review');
    expect(buttonFinder, findsOneWidget);
    final button = tester.widget<ElevatedButton>(buttonFinder);
    expect(button.onPressed, isNull);
  });

  testWidgets('approved application shows green badge and confirmation banner without awaiting review button',
      (tester) async {
    final meetup = Meetup(
      meetupId: 'm1',
      adopterId: 'u1',
      donorId: 'u2',
      adopterEmail: 'adopter@test.com',
      donorEmail: 'donor@test.com',
      petName: 'Bella',
    );
    meetup.application = ApplicationModel(
      applicationId: 'app_approved',
      meetupId: 'm1',
      userId: 'u1',
      profession: 'Doctor',
      reason: 'Spacious yard',
      verificationStatus: 'Approved',
    );

    await tester.pumpWidget(buildTestWidget(meetup: meetup));

    // Green badge
    expect(find.text('Approved'), findsOneWidget);

    // Confirmation banner
    expect(find.text('Application Approved'), findsOneWidget);

    // No awaiting review or submit button for normal user
    expect(find.text('Submitted — Awaiting Review'), findsNothing);
    expect(find.text('Submit Application'), findsNothing);
  });

  testWidgets('rejected application shows red badge, feedback banner, and resubmit button',
      (tester) async {
    final meetup = Meetup(
      meetupId: 'm1',
      adopterId: 'u1',
      donorId: 'u2',
      adopterEmail: 'adopter@test.com',
      donorEmail: 'donor@test.com',
      petName: 'Bella',
    );
    meetup.application = ApplicationModel(
      applicationId: 'app_rejected',
      meetupId: 'm1',
      userId: 'u1',
      profession: 'Engineer',
      reason: 'Incomplete notes',
      verificationStatus: 'Rejected',
    );

    await tester.pumpWidget(buildTestWidget(meetup: meetup));

    // Red badge and feedback
    expect(find.text('Rejected'), findsOneWidget);
    expect(
        find.text(
            'This application was rejected. Correct your answers and resubmit for review.'),
        findsOneWidget);

    // Enabled resubmit button
    final resubmitFinder = find.widgetWithText(ElevatedButton, 'Resubmit application');
    expect(resubmitFinder, findsOneWidget);
    final button = tester.widget<ElevatedButton>(resubmitFinder);
    expect(button.onPressed, isNotNull);
  });

  testWidgets('admin view renders Admin Section with status chips and Save review button',
      (tester) async {
    final meetup = Meetup(
      meetupId: 'm1',
      adopterId: 'u1',
      donorId: 'u2',
      adopterEmail: 'adopter@test.com',
      donorEmail: 'donor@test.com',
      petName: 'Bella',
    );
    meetup.application = ApplicationModel(
      applicationId: 'app_admin',
      meetupId: 'm1',
      userId: 'u1',
      profession: 'Engineer',
      reason: 'Home review',
      verificationStatus: 'Pending',
    );

    await tester.pumpWidget(buildTestWidget(meetup: meetup, isAdmin: true));

    // Admin section title
    expect(find.text('Admin Section'), findsOneWidget);

    // Choice chips
    expect(find.text('Pending'), findsWidgets);
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('Rejected'), findsOneWidget);

    // User info link
    expect(find.text('User Information'), findsOneWidget);

    // Save review button
    expect(find.text('Save review'), findsOneWidget);
  });
}
