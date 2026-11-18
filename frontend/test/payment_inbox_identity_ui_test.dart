import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/api_status.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/meetup_verification.dart';
import 'package:petadoption/models/response_models/user_verification.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/http_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/user_verification_view_model.dart';
import 'package:petadoption/views/transfer_payments.dart';
import 'package:petadoption/views/user_verification_page.dart';
import 'meetup_payments_ui_test.dart' show PlaceAndPaymentHttp;

class InboxHttp extends PlaceAndPaymentHttp {
  String? listed;
  @override
  Future<dynamic> getData(String endpoint) async {
    listed = endpoint;
    return super.getData(endpoint);
  }
}

class IdentityApi implements IAPIService {
  int links = 0;
  String? loadedUser;
  final record = <String, dynamic>{
    'verification_id': '8',
    'user_id': '2',
    'address': 'Donor own address',
    'verification_status': 'Pending'
  };
  @override
  Future<ApiStatus> getUserVerificationByUserId(UserVerification value) async {
    loadedUser = value.userId;
    return ApiStatus(errorCode: 'PA0004', data: record);
  }

  @override
  Future<ApiStatus> addUserVerification(UserVerification value) async {
    expect(value.userId, '2');
    return ApiStatus(errorCode: 'PA0004', data: record);
  }

  @override
  Future<ApiStatus> uploadCnicImage(String path, String userId) async {
    record['cnic_pic'] = 'https://example.com/donor-front.png';
    return ApiStatus(errorCode: 'PA0004', data: record);
  }

  @override
  Future<ApiStatus> uploadCnicBackImage(String path, String userId) async {
    record['cnic_back_pic'] = 'https://example.com/donor-back.png';
    return ApiStatus(errorCode: 'PA0004', data: record);
  }

  @override
  Future<ApiStatus> addMeetupVerification(MeetupVerification value) async {
    links++;
    return ApiStatus(errorCode: 'PA0006');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DialogStub implements IDialogService {
  @override
  Future<void> showCustomPetDialog(String messageText) async {
    final ctx = locator<NavigationService>().navigatorKey.currentContext;
    if (ctx != null && ctx.mounted) {
      await showDialog(
        context: ctx,
        builder: (_) => AlertDialog(content: Text(messageText)),
      );
    }
  }

  @override
  void showBeautifulToast(String message) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late InboxHttp api;
  late GlobalService global;
  late IdentityApi identities;
  setUp(() {
    api = InboxHttp();
    identities = IdentityApi();
    global = GlobalService()..setuser(User(userId: '2', role: 'Donor'));
    locator.registerSingleton<HttpService>(api);
    locator.registerSingleton<GlobalService>(global);
    locator.registerSingleton<IAPIService>(identities);
    locator.registerSingleton<NavigationService>(NavigationService());
    locator.registerSingleton<IDialogService>(_DialogStub());
  });
  tearDown(() => locator.reset());
  testWidgets('donor selects a named adopter from chat without a meetup',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        navigatorKey: locator<NavigationService>().navigatorKey,
        home: const TransferPaymentsPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send payment request'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adopter (#1)').last);
    await tester.pumpAndSettle();
    Future<void> fill(String label, String value) async {
      final field = find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == label);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
    }

    await fill('Amount (PKR)', '1500');
    await fill('Recipient account title', 'Recipient');
    await fill('Account / IBAN / wallet number', 'TEST ACCOUNT');
    await fill('Bank or wallet provider name', 'Test bank');
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Send payment request')));
    await tester.pumpAndSettle();
    expect(api.submitted?['adopter_id'], '1');
    expect(api.submitted?['meetup_id'], isNull);
    expect(find.text('Request sent successfully to Adopter.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
      'adopter global inbox refreshes and shows donor name regardless of current meetup',
      (tester) async {
    global.setuser(User(userId: '1', role: 'Adopter'));
    await tester.pumpWidget(MaterialApp(
        home: TransferPaymentsPage(meetup: Meetup(meetupId: 'different'))));
    await tester.pumpAndSettle();
    expect(api.listed, 'api/transfer-payments');
    api.requests = [
      {...api.row, 'donor_name': 'Recognizable Donor', 'meetup_id': null}
    ];
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(find.text('From: Recognizable Donor'), findsOneWidget);
    expect(find.text('Submit payment receipt'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  test(
      'donor submits both CNIC sides without linking to adopter meetup identity',
      () async {
    final vm = UserVerificationViewModel()
      ..cnicpath = 'front.png'
      ..cnicBackPath = 'back.png';
    final saved = await vm.addUserVerification(
        Meetup(meetupId: '1', adopterId: '1'),
        UserVerification(address: 'Donor own address'));
    expect(saved, isTrue);
    expect(identities.links, 0);
    expect(vm.submitting, isFalse);
    expect(vm.error, isNull);
    expect(vm.own?.userId, '2');
    expect(vm.own?.cnicBackPic, isNotNull);
  });
  testWidgets(
      'donor verification page loads own record instead of adopter documents',
      (tester) async {
    final vm = UserVerificationViewModel();
    await tester.pumpWidget(
        ChangeNotifierProvider<UserVerificationViewModel>.value(
            value: vm,
            child: MaterialApp(
                home: UserVerificationPage(
                    meetup: Meetup(adopterId: '1')
                      ..userVerification = UserVerification(
                          userId: '1',
                          address: 'Adopter private address',
                          cnicPic:
                              'https://example.com/adopter-private.png')))));
    await tester.pumpAndSettle();
    expect(identities.loadedUser, '2');
    expect(find.text('Donor own address'), findsOneWidget);
    expect(find.text('Adopter private address'), findsNothing);
    expect(find.text('CNIC back'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    vm.dispose();
  });
  testWidgets(
      'verification page loads cleanly when arguments/meetup are null without blank/grey scaffold',
      (tester) async {
    final vm = UserVerificationViewModel();
    await tester.pumpWidget(
        ChangeNotifierProvider<UserVerificationViewModel>.value(
            value: vm, child: const MaterialApp(home: UserVerificationPage())));
    await tester.pumpAndSettle();
    expect(find.byType(Scaffold), findsOneWidget);
    expect(find.text('My identity verification'), findsOneWidget);
    expect(identities.loadedUser, '2');
    expect(find.text('Donor own address'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    vm.dispose();
  });
  testWidgets(
      'verification page displays status lifecycle and button text transitions correctly',
      (tester) async {
    final vm = UserVerificationViewModel();
    // 1. Pending status:
    identities.record['verification_status'] = 'Pending';
    await tester.pumpWidget(
        ChangeNotifierProvider<UserVerificationViewModel>.value(
            value: vm, child: const MaterialApp(home: UserVerificationPage())));
    await tester.pumpAndSettle();
    expect(find.text('Status: Pending Admin Review'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Update & Resend Verification'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());

    // 2. Approved status:
    identities.record['verification_status'] = 'Approved';
    await tester.pumpWidget(
        ChangeNotifierProvider<UserVerificationViewModel>.value(
            value: vm, child: const MaterialApp(home: UserVerificationPage())));
    await tester.pumpAndSettle();
    expect(find.text('Status: Verified'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Update & Resend Verification'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());

    // 3. Rejected status:
    identities.record['verification_status'] = 'Rejected';
    identities.record['rejection_reason'] = 'Blurred document photo';
    await tester.pumpWidget(
        ChangeNotifierProvider<UserVerificationViewModel>.value(
            value: vm, child: const MaterialApp(home: UserVerificationPage())));
    await tester.pumpAndSettle();
    expect(find.text('Status: Rejected — please update and resend'), findsOneWidget);
    expect(find.text('Review: Blurred document photo'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Update & Resend Verification'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());

    // Reset back
    identities.record['verification_status'] = 'Pending';
    identities.record.remove('rejection_reason');
    vm.dispose();
  });
  test(
      'navigation route generates UserVerificationPage safely for null, User, String, and Meetup',
      () {
    final nullRoute = RouteManager.generateRoute(const RouteSettings(
        name: Routes.userverification,
        arguments: [TransitionType.slideBottom, null])) as PageRouteBuilder;
    expect(nullRoute, isNotNull);
    final userRoute = RouteManager.generateRoute(RouteSettings(
            name: Routes.userverification,
            arguments: [TransitionType.slideBottom, User(userId: '2')]))
        as PageRouteBuilder;
    expect(userRoute, isNotNull);
    final meetupRoute = RouteManager.generateRoute(RouteSettings(
            name: Routes.userverification,
            arguments: [TransitionType.slideBottom, Meetup(meetupId: 'm1')]))
        as PageRouteBuilder;
    expect(meetupRoute, isNotNull);
    final stringRoute = RouteManager.generateRoute(const RouteSettings(
            name: Routes.userverification,
            arguments: [TransitionType.slideBottom, 'user_123']))
        as PageRouteBuilder;
    expect(stringRoute, isNotNull);
  });
}
