import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:petadoption/helpers/form_validation.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/helpers/pakistan_locations.dart';
import 'package:petadoption/models/api_status.dart';
import 'package:petadoption/models/request_models/application_model.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/http_service.dart';
import 'package:petadoption/viewModel/application_view_model.dart';
import 'package:petadoption/views/questionnaire/questionnaire_screen.dart';
import 'package:petadoption/views/application_page.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:provider/provider.dart';

class DialogStub implements IDialogService {
  final errors = <String>[];
  @override
  void showBeautifulToast(String message) {
    errors.add(message);
  }

  @override
  Future<bool> showApiError(dynamic error) async {
    errors.add('$error');
    return false;
  }

  @override
  Future<void> showCustomPetDialog(String messageText) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class QuestionnaireHttp extends HttpService {
  int saves = 0;
  @override
  Future<dynamic> getData(String endpoint) async => http.Response(
      jsonEncode({
        'success': true,
        'data': {
          'living_space': 'apartment',
          'activity_level': 'moderate',
          'pet_experience': 'some',
          'grooming_willingness': 'moderate',
          'monthly_budget': 'medium',
          'noise_tolerance': 'medium',
          'hours_away_per_day': 4,
        }
      }),
      200);
  @override
  Future<dynamic> postData(String endpoint, Map<String, dynamic>? data,
      {Map<String, String>? customHeaders}) async {
    saves++;
    return http.Response('{"success":true}', 200);
  }
}

class ApplicationApi implements IAPIService {
  bool fail = false;
  @override
  Future<ApiStatus> addApplication(ApplicationModel input) async => fail
      ? ApiStatus(errorCode: 'PA0006', data: {'message': 'Could not save'})
      : ApiStatus(errorCode: 'PA0004', data: {
          ...input.toJson(),
          'application_id': '24',
          'verification_status': 'Pending'
        });
  @override
  Future<ApiStatus> updateApplication(ApplicationModel input) async =>
      addApplication(input);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ApplicationUnderTest extends ApplicationViewModel {
  @override
  Future<void> loading(bool state,
      {dynamic loadingText = 'Loading...'}) async {}
}

void main() {
  tearDown(() async => locator.reset());
  test(
      'email validation accepts only correctly formatted Gmail addresses',
      () {
    for (final value in [
      '@gmail.com',
      'name@gmail',
      'name@gmail.com extra',
      'a..b@gmail.com',
      '.name@gmail.com',
      'name@-gmail.com',
      'name@gmail..com',
      'name@gmail.c',
      'name@@gmail.com',
      'adopter@gmil.com',
      'name@yahoo.com',
      'name@gmail.com.evil.com',
      'name_surname@gmail.com',
      'demo.adopter@example.com'
    ]) {
      expect(FormValidation.email(value), isNotNull, reason: value);
    }
    for (final value in [
      'name@gmail.com',
      'name+tag@gmail.com',
      'First.Last@GMAIL.COM',
      ' name@gmail.com '
    ]) {
      expect(FormValidation.email(value), isNull, reason: value);
    }
  });
  testWidgets(
      'questionnaire Finish saves and returns without requesting an unregistered concrete dialog or popping a popup',
      (tester) async {
    final service = QuestionnaireHttp();
    locator.registerSingleton<HttpService>(service);
    locator.registerSingleton<IDialogService>(DialogStub());
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                    body: TextButton(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const QuestionnaireScreen())),
                  child: const Text('Open questionnaire'),
                )))));
    await tester.tap(find.text('Open questionnaire'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(service.saves, 1);
    expect(find.text('Open questionnaire'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test(
      'application save returns the saved record, reports failure and releases busy state',
      () async {
    final api = ApplicationApi();
    final dialogs = DialogStub();
    locator.registerSingleton<IAPIService>(api);
    locator.registerSingleton<IDialogService>(dialogs);
    final model = ApplicationUnderTest();
    final saved = await model.addApplication(ApplicationModel(
        meetupId: '3', profession: 'Teacher', reason: 'Please review'));
    expect(saved?.applicationId, '24');
    expect(saved?.verificationStatus, 'Pending');
    expect(model.busy, isFalse);
    api.fail = true;
    expect(await model.addApplication(ApplicationModel(meetupId: '3')), isNull);
    expect(dialogs.errors, isNotEmpty);
    expect(model.busy, isFalse);
    model.dispose();
  });
  test(
      'Pakistan city defaults are usable without GPS and invalid coordinates are rejected',
      () {
    expect(pakistanCities['Lahore']!.latitude, closeTo(31.5204, 0.001));
    expect(pakistanCities['Karachi']!.longitude, closeTo(67.0011, 0.001));
    expect(pakistanCities.containsKey('Islamabad'), isTrue);
    expect(validCoordinates(double.nan, 73), isFalse);
    expect(validCoordinates(181, 73), isFalse);
  });
  testWidgets(
      'rejected application stays editable and resubmits instead of being covered by a rejection stamp',
      (tester) async {
    final model = ApplicationUnderTest();
    locator.registerSingleton<IAPIService>(ApplicationApi());
    locator.registerSingleton<IDialogService>(DialogStub());
    locator.registerSingleton<GlobalService>(
        GlobalService()..setuser(User(userId: '10', role: 'Adopter')));
    final meetup = Meetup(
        meetupId: '3',
        adopterId: '10',
        donorId: '11',
        adopterEmail: 'a@example.com',
        donorEmail: 'd@example.com',
        petName: 'Pet');
    meetup.application = ApplicationModel(
        applicationId: '24',
        meetupId: '3',
        profession: 'Teacher',
        reason: 'Old reason',
        verificationStatus: 'Rejected');
    await tester.pumpWidget(ChangeNotifierProvider<ApplicationViewModel>.value(
        value: model, child: MaterialApp(home: ApplicationPage(meet: meetup))));
    await tester.ensureVisible(find.byType(TextFormField).last);
    await tester.enterText(
        find.byType(TextFormField).last, 'Corrected explanation');
    await tester.ensureVisible(find.text('Resubmit application'));
    await tester.tap(find.text('Resubmit application'));
    await tester.pumpAndSettle();
    expect(meetup.application?.reason, 'Corrected explanation');
    expect(meetup.application?.verificationStatus, 'Pending');
    expect(find.text('REJECTED'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    model.dispose();
  });
}
