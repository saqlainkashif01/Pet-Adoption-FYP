import 'package:flutter_test/flutter_test.dart';
import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:petadoption/services/pref_service.dart';
import 'package:petadoption/services/db_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/startup_viewmodel.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/api_status.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/request_models/message_model.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/viewModel/message_view_model.dart';
import 'package:petadoption/viewModel/search_view_model.dart';
import 'package:petadoption/viewModel/detail_view_model.dart';
import 'package:petadoption/viewModel/signup_view_model.dart';
import 'package:petadoption/viewModel/payment_view_model.dart';
import 'package:petadoption/viewModel/admin_view_models/secureMeetup_admin_view_model.dart';
import 'package:petadoption/models/request_models/delete_user.dart';
import 'package:petadoption/models/request_models/application_model.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/payment.dart';

class TestApi implements IAPIService {
  String? contactId;
  String? paymentMeetup;
  List<Map<String, dynamic>> meetups = [];
  @override
  Future<ApiStatus> getUserinfo(SingleUser user) async {
    contactId = user.userId;
    return ApiStatus(
        errorCode: 'PA0004',
        data: {'user_id': user.userId, 'name': 'Donor', 'role': 'Donor'});
  }

  @override
  Future<ApiStatus> getMeetupsBetweenUserId(Meetup meetup) async =>
      ApiStatus(errorCode: 'PA0004', data: meetups);
  @override
  Future<ApiStatus> getUserPaymentByUserId(Payment payment) async {
    paymentMeetup = payment.meetupId;
    return ApiStatus(errorCode: 'PA0004', data: {
      'payment_id': '1',
      'user_id': '10',
      'meetup_id': 'old',
      'amount': '100.00'
    });
  }

  @override
  Future<ApiStatus> getUserApplicationBYUserId(
          ApplicationModel application) async =>
      ApiStatus(errorCode: 'PA0004', data: {
        'application_id': '1',
        'user_id': '10',
        'meetup_id': 'old',
        'verification_status': 'Approved'
      });
  @override
  Future<ApiStatus> addPayment(Payment payment) async =>
      ApiStatus(errorCode: 'PA0004', data: {
        'payment_id': '1',
        'user_id': payment.userId,
        'meetup_id': payment.meetupId,
        'amount': payment.amount
      });
  int messageReads = 0;
  final sent = <Map<String, dynamic>>[];
  @override
  Future<ApiStatus> getPets({double? lat, double? lng}) async => ApiStatus(errorCode: 'PA0004', data: [
        {
          'pet_id': '1',
          'name': 'Milo',
          'breed': 'Persian',
          'is_approved': 'Approved',
          'is_live': 1,
          'status': 'available'
        },
        {
          'pet_id': '2',
          'name': 'Buddy',
          'breed': 'Labrador',
          'is_approved': 'Approved',
          'is_live': 1,
          'status': 'available'
        },
      ]);
  @override
  Future<ApiStatus> getPetsByBreedId(PetResponse pet) async =>
      ApiStatus(errorCode: 'PA0004', data: [
        {
          'pet_id': '1',
          'name': 'Milo',
          'breed': 'Persian',
          'is_approved': 'Approved',
          'is_live': 1,
          'status': 'available'
        },
      ]);
  @override
  Future<ApiStatus> addMessage(MessageModel message) async {
    sent.add({...message.toJson(), 'message_id': '${sent.length + 1}'});
    return ApiStatus(errorCode: 'PA0004', data: sent.last);
  }

  @override
  Future<ApiStatus> getMessagesBetweenUsers(MessageModel message,
      {String? petId, bool markRead = true}) async {
    messageReads++;
    return ApiStatus(errorCode: 'PA0004', data: List.of(sent));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class TestGlobal extends GlobalService {
  @override
  Future<void> getfavourites() async {}
}

class TestSearch extends SearchViewModel {
  @override
  Future<void> loading(bool state,
      {dynamic loadingText = 'Loading...'}) async {}
}

class TestMessages extends MessageViewModel {
  @override
  Future<void> loading(bool state,
      {dynamic loadingText = 'Loading...'}) async {}
}

class StartupPrefs extends PrefService {
  @override
  Future<bool> getBool(PrefKey key, {bool defaultValue = false}) async => true;
  @override
  Future<String> getString(PrefKey key, {String defaultValue = ''}) async =>
      key == PrefKey.tokenExpiresIn
          ? DateTime.now().add(const Duration(hours: 1)).toIso8601String()
          : '';
}

class StartupHive implements IHiveService<User> {
  @override
  Future<User?> getFirstOrDefault() async =>
      User(userId: '10', role: 'Adopter');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class StartupNavigation extends NavigationService {
  int navigations = 0;
  @override
  Future pushNamedAndRemoveUntil(String path, {required TransitionType args}) {
    navigations++;
    return Completer<void>()
        .future; // Navigator resolves when the destination is popped.
  }
}

class TestStartup extends StartupViewModel {
  final loadingStates = <bool>[];
  @override
  Future<void> loading(bool state, {dynamic loadingText = 'Loading...'}) async {
    loadingStates.add(state);
  }
}

void main() {
  late TestApi api;
  setUp(() {
    api = TestApi();
    locator.registerSingleton<IAPIService>(api);
    locator.registerSingleton<GlobalService>(
        TestGlobal()..setuser(User(userId: '10', role: 'Adopter')));
  });
  tearDown(() async => locator.reset());

  testWidgets(
      'saved-session startup finishes loading without waiting for the home route to close',
      (tester) async {
    final navigation = StartupNavigation();
    locator.registerSingleton<PrefService>(StartupPrefs());
    locator.registerSingleton<IHiveService<User>>(StartupHive());
    locator.registerSingleton<NavigationService>(navigation);
    await tester.pumpWidget(const SizedBox());
    final model = TestStartup();
    var completed = false;
    final startup =
        model.doStartupLogic(tester.element(find.byType(SizedBox))).then((_) {
      completed = true;
    });
    await tester.pump(const Duration(milliseconds: 200));
    expect(completed, isTrue);
    await startup;
    expect(model.loadingStates, [true, false]);
    expect(navigation.navigations, 1);
    await tester.pump(const Duration(seconds: 16));
    expect(navigation.navigations, 1);
    model.dispose();
  });

  test(
      'signup password validation matches the API length and special characters',
      () {
    final model = SignupViewModel();
    expect(model.validatePassword('TestPet?123'), isNull);
    expect(model.validatePassword('TestPet?123${'a' * 72}'), isNotNull);
    model.dispose();
  });

  test(
      'search preserves results after clearing text and respects a selected breed',
      () async {
    final model = TestSearch();
    await model.getPets();
    model.search(' milo ');
    expect(model.pets!.map((p) => p.petId), ['1']);
    model.search('');
    expect(model.pets, hasLength(2));
    await model.getPetsByBreedId('1');
    model.search('Buddy');
    expect(model.pets, isEmpty);
    model.search('');
    expect(model.pets!.map((p) => p.petId), ['1']);
    model.dispose();
  });

  testWidgets(
      'chat sends through the API, refreshes, and stops polling on exit',
      (tester) async {
    final model = TestMessages()
      ..senderId = '10'
      ..receiverId = '20';
    expect(await model.sendMessage(MessageModel(content: ' Hello ')), isTrue);
    expect(api.sent.single['content'], 'Hello');
    expect(model.messages!.single.content, 'Hello');
    expect(await model.sendMessage(MessageModel(content: '   ')), isFalse);
    model.initSocket('10', '20');
    final initialReads = api.messageReads;
    await tester.pump(const Duration(seconds: 5));
    expect(api.messageReads, initialReads + 1);
    model.dispose();
    await tester.pump(const Duration(seconds: 10));
    expect(api.messageReads, initialReads + 1);
  });

  test('pet detail loads the donor through the public contact endpoint',
      () async {
    final model = DetailViewModel();
    await model.getUser('20');
    expect(api.contactId, '20');
    expect(model.user!.userId, '20');
    model.dispose();
  });

  test('meetup JSON is decoded and an empty conversation clears previous data',
      () async {
    final secure = SecureMeetupAdminViewModel();
    locator.registerSingleton<SecureMeetupAdminViewModel>(secure);
    api.meetups = [
      {'meetup_id': '3', 'donor_id': '20', 'adopter_id': '10'}
    ];
    final model = TestMessages()..receiverId = '20';
    await model.addDonorActions();
    expect(model.meets!.meetupId, '3');
    expect(secure.meets!.meetupId, '3');
    api.meetups = [];
    await model.addDonorActions();
    expect(model.meets, isNull);
    expect(secure.meets, isNull);
    model.dispose();
    secure.dispose();
  });

  test('a payment or application for another meetup never unlocks this one',
      () async {
    final model = SecureMeetupAdminViewModel()
      ..isAdopter = true
      ..meets = Meetup(meetupId: 'new', addVerification: 'Applied');
    await model.getPaymentInfo('10');
    await model.getApplicationInfo('10');
    expect(api.paymentMeetup, 'new');
    expect(model.payment, isNull);
    expect(model.application, isNull);
    model.isLock();
    expect(model.verificationLock, isTrue);
    model.dispose();
  });

  test(
      'confirmed payment uses server status without a forbidden client status update',
      () async {
    final secure = SecureMeetupAdminViewModel()
      ..isAdopter = true
      ..meets = Meetup(meetupId: '3', addVerification: 'Applied');
    locator.registerSingleton<SecureMeetupAdminViewModel>(secure);
    final model = PaymentViewModel()
      ..meetup = Meetup(meetupId: '3')
      ..user = User(userId: '10');
    expect(await model.addPayment(100), isTrue);
    expect(secure.payment!.meetupId, '3');
    expect(secure.verificationLock, isFalse);
    model.dispose();
    secure.dispose();
  });
}
