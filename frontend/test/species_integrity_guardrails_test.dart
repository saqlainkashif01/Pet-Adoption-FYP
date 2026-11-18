import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/api_status.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/message.dart';
import 'package:petadoption/models/request_models/animal_breed_request.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/models/response_models/user_verification.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/services/pref_service.dart';
import 'package:petadoption/services/pet_discovery_service.dart';
import 'package:petadoption/viewModel/admin_view_models/pet_admin_view_model.dart';
import 'package:petadoption/viewModel/pet_view_model.dart';
import 'package:petadoption/viewModel/startup_viewmodel.dart';
import 'package:petadoption/views/modals/admin_modals/pet_edit_modal.dart';
import 'package:petadoption/views/pet_page.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubApiService implements IAPIService {
  PetResponse? lastUpdatedPet;
  String? lastUploadedImagePetId;

  @override
  Future<ApiStatus> getAnimalBreed(GetAnimal breed) async {
    if (breed.id == '2') {
      return ApiStatus(errorCode: 'PA0004', data: [
        {
          'breed_id': '21',
          'animal_id': '2',
          'name': 'Persian',
          'animal': 'Cat'
        },
        // Deliberately include a mismatched row to verify client-side strict filter
        {'breed_id': '11', 'animal_id': '1', 'name': 'Beagle', 'animal': 'Dog'},
      ]);
    }
    if (breed.id == '3') {
      return ApiStatus(errorCode: 'PA0004', data: [
        {
          'breed_id': '31',
          'animal_id': '3',
          'name': 'Parakeet',
          'animal': 'Bird'
        },
      ]);
    }
    return ApiStatus(errorCode: 'PA0004', data: [
      {'breed_id': '11', 'animal_id': '1', 'name': 'Beagle', 'animal': 'Dog'},
      {'breed_id': '12', 'animal_id': '1', 'name': 'Shih Tzu', 'animal': 'Dog'},
    ]);
  }

  @override
  Future<ApiStatus> getAnimalType() async {
    return ApiStatus(errorCode: 'PA0004', data: [
      {'animal_id': '1', 'name': 'Dog'},
      {'animal_id': '2', 'name': 'Cat'},
      {'animal_id': '3', 'name': 'Bird'},
    ]);
  }

  @override
  Future<ApiStatus> updatePet(PetResponse pet) async {
    lastUpdatedPet = pet;
    return ApiStatus(errorCode: 'PA0004', data: pet.toJson());
  }

  @override
  Future<ApiStatus> uploadPetImage(String filePath, String petId) async {
    lastUploadedImagePetId = petId;
    return ApiStatus(
        errorCode: 'PA0004', data: {'image_url': '/uploads/cat.jpg'});
  }

  @override
  Future<ApiStatus> getUserVerificationByUserId(UserVerification user) async {
    return ApiStatus(
      errorCode: 'PA0004',
      statusCode: 200,
      data: {
        'verification_id': 1,
        'user_id': user.userId,
        'verification_status': 'Approved',
        'address': 'Lahore, Pakistan',
      },
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubDialogService implements IDialogService {
  List<String?> lastSelectItems = [];
  int nextSelectIndex = 0;

  @override
  Future<int> showSelect(Message message) async {
    lastSelectItems = List<String?>.from(message.items ?? []);
    return nextSelectIndex;
  }

  @override
  Future<bool> showAlert(Message message) async => true;

  @override
  Future<bool> showApiError(dynamic error) async => false;

  @override
  void showBeautifulToast(String message) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubGlobalService extends GlobalService {
  @override
  Future<void> getfavourites() async {}
}

class _StubNavigationService extends NavigationService {}

class _StubStartupViewModel extends StartupViewModel {}

class _TestPetViewModel extends PetViewModel {
  @override
  Future<void> loading(bool state,
      {dynamic loadingText = 'Loading...'}) async {}
}

class _TestPetAdminViewModel extends PetAdminViewModel {
  @override
  Future<void> loading(bool state,
      {dynamic loadingText = 'Loading...'}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _StubApiService api;
  late _StubDialogService dialog;
  late _TestPetViewModel petViewModel;
  late _TestPetAdminViewModel petAdminViewModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    api = _StubApiService();
    dialog = _StubDialogService();
    locator.registerSingleton<IAPIService>(api);
    locator.registerSingleton<IDialogService>(dialog);
    locator.registerSingleton<GlobalService>(
      _StubGlobalService()
        ..setuser(User(userId: '10', role: 'Donor'))
        ..setActiveRole('Donor'),
    );
    locator.registerSingleton<NavigationService>(_StubNavigationService());
    final prefService = PrefService();
    await prefService.init();
    locator.registerSingleton<PrefService>(prefService);
    locator.registerSingleton<StartupViewModel>(_StubStartupViewModel());

    petViewModel = _TestPetViewModel();
    locator.registerSingleton<PetViewModel>(petViewModel);
    petAdminViewModel = _TestPetAdminViewModel();
  });

  tearDown(() async {
    petAdminViewModel.dispose();
    petViewModel.dispose();
    await locator.reset();
  });

  testWidgets(
      'locks Animal Type on both approved and pending listings with appropriate caption',
      (tester) async {
    final approvedCat = PetResponse.fromJson({
      'pet_id': '101',
      'donor_id': '10',
      'name': 'Whiskers',
      'animal_id': '2',
      'animal': 'Cat',
      'breed_id': '21',
      'breed': 'Persian',
      'age': 2,
      'gender': 'Female',
      'description': 'Calm indoor cat',
      'image': '/uploads/cat.jpg',
      'is_approved': 'Approved',
      'is_live': true,
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<PetAdminViewModel>.value(
        value: petAdminViewModel,
        child: MaterialApp(
          home: PetEditModal(key: const ValueKey('approved'), pet: approvedCat),
        ),
      ),
    );
    await tester.pump();

    expect(
        find.text('Species cannot be changed after approval'), findsOneWidget);
    final animalTypeField = tester.widget<TextFormField>(
      find.byWidgetPredicate(
        (w) => w is TextFormField && w.controller?.text == 'Cat',
      ),
    );
    expect(animalTypeField.enabled, isFalse);

    // Pending & not-live listing also keeps Animal Type permanently locked from manual editing
    final pendingPet = PetResponse.fromJson({
      'pet_id': '102',
      'donor_id': '10',
      'name': 'Rex',
      'animal_id': '1',
      'animal': 'Dog',
      'breed_id': '11',
      'breed': 'Beagle',
      'age': 1,
      'gender': 'Male',
      'description': 'Friendly pup',
      'image': '/uploads/dog.jpg',
      'is_approved': 'Pending',
      'is_live': false,
    });

    final pendingAdminVm = _TestPetAdminViewModel();
    await tester.pumpWidget(
      ChangeNotifierProvider<PetAdminViewModel>.value(
        value: pendingAdminVm,
        child: MaterialApp(
          home: PetEditModal(key: const ValueKey('pending'), pet: pendingPet),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Species cannot be changed after approval'), findsNothing);
    expect(find.text('Verified from photo by AI'), findsOneWidget);
    final pendingAnimalField = tester.widget<TextFormField>(
      find.byWidgetPredicate(
        (w) => w is TextFormField && w.controller?.text == 'Dog',
      ),
    );
    expect(pendingAnimalField.enabled, isFalse);
    pendingAdminVm.getAnimalType();
    expect(pendingAdminVm.pet!.animal, 'Dog');
    pendingAdminVm.dispose();
  });

  test(
      'breed picker strictly displays only breeds matching the pet Animal Type',
      () async {
    // Simulate Add Pet draft previously having Dog selected in PetViewModel
    petViewModel.selectedAnimalTypeId = '1';
    petViewModel.selectedAnimalTypeName = 'Dog';

    final catPet = PetResponse.fromJson({
      'pet_id': '101',
      'donor_id': '10',
      'name': 'Milo',
      'animal_id': '2',
      'animal': 'Cat',
      'breed_id': '21',
      'breed': 'Persian',
      'image': '/uploads/cat.jpg',
      'is_approved': 'Approved',
      'is_live': true,
    });
    petAdminViewModel.setPet(catPet);

    await petAdminViewModel.getBreeds();

    expect(dialog.lastSelectItems, contains('Persian'));
    expect(dialog.lastSelectItems, contains('Siamese'));
    expect(dialog.lastSelectItems, isNot(contains('Beagle')));
    expect(dialog.lastSelectItems, isNot(contains('Golden Retriever')));
  });

  test(
      'Change Image rejects mismatched confident species prediction and preserves existing photo',
      () async {
    final catPet = PetResponse.fromJson({
      'pet_id': '101',
      'donor_id': '10',
      'name': 'Milo',
      'animal_id': '2',
      'animal': 'Cat',
      'breed_id': '21',
      'breed': 'Persian',
      'image': '/uploads/cat.jpg',
      'is_approved': 'Approved',
      'is_live': true,
      'recognition': {
        'species': 'cat',
        'status': 'suggested',
        'candidates': [
          {'label': 'Persian', 'species': 'cat', 'score': 0.91},
        ],
      },
    });
    petAdminViewModel.setPet(catPet);
    petAdminViewModel.recognizePhotoOverride = (_) async => {
          'species': 'dog',
          'species_confident': true,
          'status': 'suggested',
          'candidates': [
            {'label': 'Samoyed', 'species': 'dog', 'score': 0.94},
          ],
          'recognition_token': 'dog-token',
        };

    final dogPhoto = XFile.fromData(
      Uint8List.fromList([1, 2, 3, 4]),
      name: 'dog.jpg',
    );
    final error = await petAdminViewModel.validateAndSelectImage(dogPhoto);

    expect(
      error,
      'Selected image appears to be a Dog, which does not match this Cat listing',
    );
    expect(petAdminViewModel.path, isNull);
    expect(petAdminViewModel.selectedPhotoBytes, isNull);
    expect(petAdminViewModel.recognitionToken, isNull);
    expect(
      petAdminViewModel.pet!.recognition['candidates'][0]['label'],
      'Persian',
    );
  });

  test(
      'Change Image accepts matching species and updates stored AI breed suggestions and recognition_token',
      () async {
    final catPet = PetResponse.fromJson({
      'pet_id': '101',
      'donor_id': '10',
      'name': 'Milo',
      'animal_id': '2',
      'animal': 'Cat',
      'breed_id': '21',
      'breed': 'Persian',
      'image': '/uploads/cat.jpg',
      'is_approved': 'Approved',
      'is_live': true,
      'recognition': {
        'species': 'cat',
        'status': 'suggested',
        'candidates': [
          {'label': 'Persian', 'species': 'cat', 'score': 0.72},
        ],
      },
    });
    petAdminViewModel.setPet(catPet);
    petAdminViewModel.recognizePhotoOverride = (_) async => {
          'species': 'cat',
          'species_confident': true,
          'status': 'suggested',
          'candidates': [
            {'label': 'Siamese', 'species': 'cat', 'score': 0.89},
          ],
          'recognition_token': 'signed-cat-token',
        };

    final catPhoto = XFile.fromData(
      Uint8List.fromList([5, 6, 7, 8]),
      name: 'cat.jpg',
    );
    final error = await petAdminViewModel.validateAndSelectImage(catPhoto);

    expect(error, isNull);
    expect(petAdminViewModel.recognitionToken, 'signed-cat-token');
    expect(
      petAdminViewModel.pet!.recognition['candidates'][0]['label'],
      'Siamese',
    );
    expect(petAdminViewModel.pet!.recognition.containsKey('recognition_token'),
        isFalse);

    final saveResult = await petAdminViewModel.updatePet(
      'Milo',
      2,
      'Updated description',
      null,
    );
    expect(saveResult.success, isTrue);
    expect(api.lastUpdatedPet?.recognitionToken, 'signed-cat-token');
    expect(
        api.lastUpdatedPet?.toJson()['recognition_token'], 'signed-cat-token');
    expect(api.lastUpdatedPet?.imageBytes, isNotNull);
  });

  testWidgets(
      'Add Pet disables Animal Type and Breed until a photo is uploaded',
      (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<PetViewModel>.value(
        value: petViewModel,
        child: const MaterialApp(
          home: PetPage(),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.text('Upload a clear pet photo first to detect animal type'),
      findsOneWidget,
    );

    final animalField = tester.widget<DefaultTextInput>(
      find.byWidgetPredicate(
        (w) => w is DefaultTextInput && w.hintText == 'Animal Type',
      ),
    );
    final breedField = tester.widget<DefaultTextInput>(
      find.byWidgetPredicate(
        (w) => w is DefaultTextInput && w.hintText == 'Breed Type',
      ),
    );
    expect(animalField.enabled, isFalse);
    expect(breedField.enabled, isFalse);

    final submitRes = await petViewModel.addPet('Buddy', 2, 'No photo');
    expect(submitRes.success, isFalse);
    expect(
      submitRes.message,
      'Upload a clear pet photo first to detect animal type.',
    );
  });

  test(
      'Add Pet rejects < 0.50 confidence photo, auto-detects & locks Dog/Cat >= 0.50, and preserves prior verified photo on rejected replacement',
      () async {
    // 0) Low-confidence photo with no prior photo must be rejected without attaching
    petViewModel.recognizePhotoOverride = (_) async => {
          'species': 'dog',
          'species_confident': false,
          'status': 'uncertain',
          'candidates': [
            {'label': 'Beagle', 'species': 'dog', 'score': 0.42},
          ],
        };
    final blurryPhoto = XFile.fromData(
      Uint8List.fromList([7, 7, 7, 7]),
      name: 'blurry.jpg',
    );
    final initialReject = await petViewModel.analyzePhotoAndApply(blurryPhoto);
    expect(
      initialReject,
      'Unable to identify the pet clearly. Please upload a clear, well-lit photo of your cat, dog, or bird.',
    );
    expect(petViewModel.hasPhoto, isFalse);
    expect(petViewModel.selectedAnimalTypeName, isNull);
    expect(petViewModel.selectedBreedName, isNull);
    expect(petViewModel.isBreedLocked, isTrue);
    expect(
      petViewModel.animalTypeHelperText,
      'Upload a clear pet photo first to detect animal type',
    );

    // 1) High-confidence Dog detection (>= 0.50)
    petViewModel.recognizePhotoOverride = (_) async => {
          'species': 'dog',
          'species_confident': true,
          'status': 'suggested',
          'candidates': [
            {'label': 'Beagle', 'species': 'dog', 'score': 0.88},
          ],
          'recognition_token': 'dog-rec-token',
        };
    final dogPhoto = XFile.fromData(
      Uint8List.fromList([1, 2, 3, 4]),
      name: 'dog.jpg',
    );
    final dogErr = await petViewModel.analyzePhotoAndApply(dogPhoto);
    expect(dogErr, isNull);

    expect(petViewModel.selectedAnimalTypeName, 'Dog');
    expect(petViewModel.selectedAnimalTypeId, '1');
    expect(petViewModel.isAnimalTypeLockedByAi, isTrue);
    expect(petViewModel.isAnimalTypeLocked, isTrue);
    expect(petViewModel.isBreedLocked, isFalse);
    expect(petViewModel.animalTypeHelperText, 'Verified from photo by AI');
    expect(petViewModel.selectedBreedName, 'Beagle');
    expect(petViewModel.selectedBreedId, '11');

    // Manual animal type selection must be ignored
    dialog.nextSelectIndex = 1; // Cat
    await petViewModel.getAnimalType();
    expect(petViewModel.selectedAnimalTypeName, 'Dog');

    // User can still pick another breed within Dog (e.g. Shih Tzu)
    dialog.nextSelectIndex = 1; // Shih Tzu in Dog list
    await petViewModel.getAnimalBreed(petViewModel.selectedAnimalTypeId);
    expect(dialog.lastSelectItems, contains('Beagle'));
    expect(dialog.lastSelectItems, contains('Shih Tzu'));
    expect(dialog.lastSelectItems, isNot(contains('Persian')));
    expect(petViewModel.selectedBreedName, 'Shih Tzu');

    // 2) Replacing photo with high-confidence Cat overwrites Dog -> Cat and locks it
    petViewModel.recognizePhotoOverride = (_) async => {
          'species': 'cat',
          'species_confident': true,
          'status': 'suggested',
          'candidates': [
            {'label': 'Persian', 'species': 'cat', 'score': 0.79},
          ],
          'recognition_token': 'cat-rec-token',
        };
    final catPhoto = XFile.fromData(
      Uint8List.fromList([9, 8, 7, 6]),
      name: 'cat.jpg',
    );
    final catErr = await petViewModel.analyzePhotoAndApply(catPhoto);
    expect(catErr, isNull);

    expect(petViewModel.selectedAnimalTypeName, 'Cat');
    expect(petViewModel.isAnimalTypeLockedByAi, isTrue);
    expect(petViewModel.selectedBreedName, 'Persian');

    // 3) Low-confidence (< 0.50) replacement rejects photo and keeps Cat/Persian intact
    petViewModel.recognizePhotoOverride = (_) async => {
          'species': 'bird',
          'species_confident': false,
          'status': 'low_confidence',
          'candidates': [
            {'label': 'Parakeet', 'species': 'bird', 'score': 0.31},
          ],
          'recognition_token': 'bird-rec-token',
        };
    final birdPhoto = XFile.fromData(
      Uint8List.fromList([4, 3, 2, 1]),
      name: 'bird.jpg',
    );
    final rejectErr = await petViewModel.analyzePhotoAndApply(birdPhoto);
    expect(
      rejectErr,
      'Unable to identify the pet clearly. Please upload a clear, well-lit photo of your cat, dog, or bird.',
    );
    expect(petViewModel.isAnimalTypeLockedByAi, isTrue);
    expect(petViewModel.isAnimalTypeLocked, isTrue);
    expect(petViewModel.selectedAnimalTypeName, 'Cat');
    expect(petViewModel.selectedBreedName, 'Persian');
    expect(petViewModel.recognitionToken, 'cat-rec-token');
  });

  testWidgets(
      'Edit Pet locks Animal Type with AI caption when Change Image detects Dog/Cat >= 0.50 and rejects < 0.50 on pending listing',
      (tester) async {
    final pendingPet = PetResponse.fromJson({
      'pet_id': '205',
      'donor_id': '10',
      'name': 'Rex',
      'animal_id': '1',
      'animal': 'Dog',
      'breed_id': '11',
      'breed': 'Beagle',
      'age': 2,
      'gender': 'Male',
      'description': 'Pending dog',
      'image': '/uploads/dog.jpg',
      'is_approved': 'Pending',
      'is_live': false,
    });

    petAdminViewModel.setPet(pendingPet);
    petAdminViewModel.recognizePhotoOverride = (_) async => {
          'species': 'cat',
          'species_confident': false,
          'status': 'uncertain',
          'candidates': [
            {'label': 'Persian', 'species': 'cat', 'score': 0.41},
          ],
        };

    await tester.pumpWidget(
      ChangeNotifierProvider<PetAdminViewModel>.value(
        value: petAdminViewModel,
        child: MaterialApp(
          home:
              PetEditModal(key: const ValueKey('pending-ai'), pet: pendingPet),
        ),
      ),
    );
    await tester.pump();

    final lowConfPhoto = XFile.fromData(
      Uint8List.fromList([1, 2, 3, 4]),
      name: 'unclear.jpg',
    );
    final lowConfErr =
        await petAdminViewModel.validateAndSelectImage(lowConfPhoto);
    expect(
      lowConfErr,
      'Unable to identify the pet clearly. Please upload a clear, well-lit photo of your cat, dog, or bird.',
    );
    expect(petAdminViewModel.path, isNull);
    expect(petAdminViewModel.selectedPhotoBytes, isNull);
    expect(petAdminViewModel.pet!.animal, 'Dog');
    expect(petAdminViewModel.pet!.breed, 'Beagle');

    petAdminViewModel.recognizePhotoOverride = (_) async => {
          'species': 'cat',
          'species_confident': true,
          'status': 'suggested',
          'candidates': [
            {'label': 'Persian', 'species': 'cat', 'score': 0.84},
          ],
          'recognition_token': 'pending-cat-token',
        };

    final catPhoto = XFile.fromData(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      ),
      name: 'cat.jpg',
    );
    final error = await petAdminViewModel.validateAndSelectImage(catPhoto);
    expect(error, isNull);
    await tester.pump();

    expect(petAdminViewModel.pet!.animal, 'Cat');
    expect(petAdminViewModel.pet!.breed, 'Persian');
    expect(petAdminViewModel.isAnimalTypeLockedByAi, isTrue);
    expect(petAdminViewModel.isAnimalTypeDisabled, isTrue);
    expect(find.text('Verified from photo by AI'), findsOneWidget);
  });

  test(
      'Aggregates top-3 CNN probabilities for mixed Dog & Cat (< 0.50 top breed, >= 0.50 top-3 sum) and rejects < 0.50 top-3 sum',
      () async {
    final dogIndices = <int>[];
    final catIndices = <int>[];
    for (int i = 0; i < PetDiscoveryService.cnnClasses.length; i++) {
      if (PetDiscoveryService.cnnClasses[i].species == 'dog') {
        dogIndices.add(i);
      } else {
        catIndices.add(i);
      }
    }
    expect(dogIndices.length, 25);
    expect(catIndices.length, 12);

    // 1) Mixed dog: top-3 dog breeds sum to 0.56 (>= 0.50), top single breed = 0.22 (< 0.50)
    final mixedDogVector = List<double>.filled(37, 0.0);
    mixedDogVector[dogIndices[0]] = 0.22;
    mixedDogVector[dogIndices[1]] = 0.18;
    mixedDogVector[dogIndices[2]] = 0.16;
    mixedDogVector[dogIndices[3]] = 0.14;
    mixedDogVector[catIndices[0]] = 0.30;

    petViewModel.recognizePhotoOverride = (_) async => {
          'probabilities': mixedDogVector,
          'recognition_token': 'mixed-dog-token',
        };
    final mixedDogPhoto = XFile.fromData(
      Uint8List.fromList([1, 3, 5, 7]),
      name: 'mixed_dog.jpg',
    );
    final dogErr = await petViewModel.analyzePhotoAndApply(mixedDogPhoto);
    expect(dogErr, isNull);
    expect(petViewModel.selectedAnimalTypeName, 'Dog');
    expect(petViewModel.isAnimalTypeLockedByAi, isTrue);
    expect(petViewModel.animalTypeHelperText, 'Verified from photo by AI');
    expect(petViewModel.selectedBreedName, 'Mixed Breed');
    expect(petViewModel.topVisualMatches.length, 3);
    expect(
      petViewModel.topVisualMatches.first['label'],
      PetDiscoveryService.cnnClasses[dogIndices[0]].label,
    );

    // Donor can still pick a manual Dog breed such as Shih Tzu
    dialog.nextSelectIndex = 1; // Shih Tzu in Dog list
    await petViewModel.getAnimalBreed(petViewModel.selectedAnimalTypeId);
    expect(petViewModel.selectedBreedName, 'Shih Tzu');

    // 2) Mixed cat: 3 cat breeds sum to 0.82 (>= 0.70), top single breed = 0.34 (< 0.50)
    final mixedCatVector = List<double>.filled(37, 0.0);
    mixedCatVector[catIndices[0]] = 0.34;
    mixedCatVector[catIndices[1]] = 0.26;
    mixedCatVector[catIndices[2]] = 0.22;
    mixedCatVector[dogIndices[0]] = 0.18;

    petViewModel.recognizePhotoOverride = (_) async => {
          'probabilities': mixedCatVector,
          'recognition_token': 'mixed-cat-token',
        };
    final mixedCatPhoto = XFile.fromData(
      Uint8List.fromList([2, 4, 6, 8]),
      name: 'mixed_cat.jpg',
    );
    final catErr = await petViewModel.analyzePhotoAndApply(mixedCatPhoto);
    expect(catErr, isNull);
    expect(petViewModel.selectedAnimalTypeName, 'Cat');
    expect(petViewModel.selectedBreedName, 'Mixed Breed');
    expect(petViewModel.topVisualMatches.length, 3);

    // 3) Ambiguous animal: top-3 dog = 0.45 (< 0.50), top-3 cat = 0.46 (< 0.50) -> reject!
    final ambiguousVector = List<double>.filled(37, 0.0);
    ambiguousVector[dogIndices[0]] = 0.18;
    ambiguousVector[dogIndices[1]] = 0.15;
    ambiguousVector[dogIndices[2]] = 0.12;
    ambiguousVector[dogIndices[3]] = 0.09;
    ambiguousVector[catIndices[0]] = 0.19;
    ambiguousVector[catIndices[1]] = 0.15;
    ambiguousVector[catIndices[2]] = 0.12;

    petViewModel.recognizePhotoOverride = (_) async => {
          'probabilities': ambiguousVector,
          'recognition_token': 'ambiguous-token',
        };
    final unclearPhoto = XFile.fromData(
      Uint8List.fromList([9, 9, 9, 9]),
      name: 'ambiguous.jpg',
    );
    final ambiguousErr = await petViewModel.analyzePhotoAndApply(unclearPhoto);
    expect(ambiguousErr, PetViewModel.unclearPhotoDialogMessage);
    // Prior verified Cat / Mixed Breed state remains intact
    expect(petViewModel.selectedAnimalTypeName, 'Cat');
    expect(petViewModel.selectedBreedName, 'Mixed Breed');
  });

  testWidgets(
      'Edit Pet aggregates 37 CNN probabilities for mixed Dog, locks Dog, pre-fills Mixed Breed, and shows top-3 matches',
      (tester) async {
    final dogIndices = <int>[];
    final catIndices = <int>[];
    for (int i = 0; i < PetDiscoveryService.cnnClasses.length; i++) {
      if (PetDiscoveryService.cnnClasses[i].species == 'dog') {
        dogIndices.add(i);
      } else {
        catIndices.add(i);
      }
    }

    final mixedDogVector = List<double>.filled(37, 0.0);
    mixedDogVector[dogIndices[0]] = 0.30;
    mixedDogVector[dogIndices[1]] = 0.25;
    mixedDogVector[dogIndices[2]] = 0.20;
    mixedDogVector[catIndices[0]] = 0.25;

    final pendingPet = PetResponse.fromJson({
      'pet_id': '305',
      'donor_id': '10',
      'name': 'Buddy',
      'animal_id': '2',
      'animal': 'Cat',
      'breed_id': '21',
      'breed': 'Persian',
      'age': 3,
      'gender': 'Male',
      'description': 'Pending pet',
      'image': '/uploads/pet.jpg',
      'is_approved': 'Pending',
      'is_live': false,
    });

    petAdminViewModel.setPet(pendingPet);
    petAdminViewModel.recognizePhotoOverride = (_) async => {
          'probabilities': mixedDogVector,
          'recognition_token': 'edit-mixed-dog-token',
        };

    await tester.pumpWidget(
      ChangeNotifierProvider<PetAdminViewModel>.value(
        value: petAdminViewModel,
        child: MaterialApp(
          home: PetEditModal(
            key: const ValueKey('pending-mixed-dog'),
            pet: pendingPet,
          ),
        ),
      ),
    );
    await tester.pump();

    final mixedDogPhoto = XFile.fromData(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      ),
      name: 'mixed_dog.jpg',
    );
    final err = await petAdminViewModel.validateAndSelectImage(mixedDogPhoto);
    expect(err, isNull);
    await tester.pump();

    expect(petAdminViewModel.pet!.animal, 'Dog');
    expect(petAdminViewModel.pet!.breed, 'Mixed Breed');
    expect(petAdminViewModel.topVisualMatches.length, 3);
    expect(find.text('Top visual matches'), findsOneWidget);
    expect(
      find.text(
          '${PetDiscoveryService.cnnClasses[dogIndices[0]].label} (30.0%)'),
      findsOneWidget,
    );
    expect(
      find.text(
          '${PetDiscoveryService.cnnClasses[dogIndices[1]].label} (25.0%)'),
      findsOneWidget,
    );
    expect(
      find.text(
          '${PetDiscoveryService.cnnClasses[dogIndices[2]].label} (20.0%)'),
      findsOneWidget,
    );
  });

  testWidgets(
      'Add Pet tiered Bird flow: auto-fills breed when #1 >= 70%, leaves empty with inline note when < 70%, and filters breeds to Bird only',
      (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<PetViewModel>.value(
        value: petViewModel,
        child: const MaterialApp(
          home: PetPage(),
        ),
      ),
    );
    await tester.pump();

    // 1) Bird with top-3 >= 50% and #1 < 70% (Lorikeet 58.3%):
    //    locks Animal Type = Bird, leaves Breed empty, shows inline note below Animal Type
    petViewModel.recognizePhotoOverride = (_) async => {
          'model_version': 'imagenet-mobilenetv2-birds-v1',
          'species': 'bird',
          'species_confident': true,
          'status': 'suggested',
          'candidates': [
            {'label': 'Lorikeet', 'species': 'bird', 'score': 0.583},
            {'label': 'Macaw', 'species': 'bird', 'score': 0.12},
          ],
          'note':
              'Limited bird species coverage from ImageNet; varieties and ancestry are not identified. Scores are model outputs, not verified probabilities.',
          'recognition_token': 'bird-low-tier-token',
        };

    final lowTierBirdPhoto = XFile.fromData(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      ),
      name: 'lorikeet.jpg',
    );
    final lowTierErr =
        await petViewModel.analyzePhotoAndApply(lowTierBirdPhoto);
    expect(lowTierErr, isNull);
    await tester.pump();

    // Auto-locked to Bird with AI caption and inline helper banner (no modal)
    expect(petViewModel.selectedAnimalTypeName, 'Bird');
    expect(petViewModel.selectedAnimalTypeId, '3');
    expect(petViewModel.isAnimalTypeLockedByAi, isTrue);
    expect(petViewModel.isAnimalTypeLocked, isTrue);
    expect(petViewModel.isBirdDetected, isTrue);
    expect(petViewModel.shouldShowBirdCoverageNote, isTrue);
    expect(find.text('Verified from photo by AI'), findsOneWidget);
    expect(
      find.text(
        'Limited bird species coverage from ImageNet; please select the bird variety manually below.',
      ),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);

    // Animal Type cannot be manually changed
    dialog.nextSelectIndex = 0; // Dog
    await petViewModel.getAnimalType();
    expect(petViewModel.selectedAnimalTypeName, 'Bird');

    // Breed Type is enabled and initially empty (not guessing when #1 < 70%)
    expect(petViewModel.isBreedLocked, isFalse);
    expect(petViewModel.selectedBreedName, isNull);
    expect(petViewModel.selectedBreedId, isNull);
    final breedField = tester.widget<DefaultTextInput>(
      find.byWidgetPredicate(
        (w) => w is DefaultTextInput && w.hintText == 'Breed Type',
      ),
    );
    expect(breedField.enabled, isTrue);

    // Breed picker strictly filters to Bird varieties
    dialog.nextSelectIndex = 0; // Parakeet from stub API
    await petViewModel.getAnimalBreed(petViewModel.selectedAnimalTypeId);
    expect(dialog.lastSelectItems, contains('Parakeet'));
    expect(dialog.lastSelectItems, contains('Budgerigar'));
    expect(dialog.lastSelectItems, contains('Cockatiel'));
    expect(dialog.lastSelectItems, isNot(contains('Beagle')));
    expect(dialog.lastSelectItems, isNot(contains('Persian')));
    expect(petViewModel.selectedBreedName, 'Parakeet');

    // 2) Bird with top-3 >= 50% and #1 >= 70% (Macaw 99.2%):
    //    locks Animal Type = Bird, auto-fills Macaw, hides manual-selection note, allows manual override
    petViewModel.recognizePhotoOverride = (_) async => {
          'model_version': 'imagenet-mobilenetv2-birds-v1',
          'species': 'bird',
          'species_confident': true,
          'status': 'suggested',
          'candidates': [
            {'label': 'Macaw', 'species': 'bird', 'score': 0.992},
            {'label': 'Lorikeet', 'species': 'bird', 'score': 0.005},
          ],
          'recognition_token': 'bird-high-tier-token',
        };
    final highTierBirdPhoto = XFile.fromData(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      ),
      name: 'macaw.jpg',
    );
    final highTierErr =
        await petViewModel.analyzePhotoAndApply(highTierBirdPhoto);
    expect(highTierErr, isNull);
    await tester.pump();

    expect(petViewModel.selectedAnimalTypeName, 'Bird');
    expect(petViewModel.selectedBreedName, 'Macaw');
    expect(petViewModel.shouldShowBirdCoverageNote, isFalse);
    expect(
      find.text(
        'Limited bird species coverage from ImageNet; please select the bird variety manually below.',
      ),
      findsNothing,
    );

    // Donor can still manually change pre-filled bird breed to another Bird breed
    dialog.nextSelectIndex = 0; // Parakeet
    await petViewModel.getAnimalBreed(petViewModel.selectedAnimalTypeId);
    expect(petViewModel.selectedBreedName, 'Parakeet');

    // 3) Uploading a Dog photo updates Animal Type to Dog and pre-fills Beagle
    petViewModel.recognizePhotoOverride = (_) async => {
          'species': 'dog',
          'species_confident': true,
          'status': 'suggested',
          'candidates': [
            {'label': 'Beagle', 'species': 'dog', 'score': 0.90},
          ],
          'recognition_token': 'dog-replace-token',
        };
    final dogPhoto = XFile.fromData(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      ),
      name: 'dog.jpg',
    );
    final dogErr = await petViewModel.analyzePhotoAndApply(dogPhoto);
    expect(dogErr, isNull);
    await tester.pump();
    expect(petViewModel.selectedAnimalTypeName, 'Dog');
    expect(petViewModel.isBirdDetected, isFalse);
    expect(petViewModel.selectedBreedName, 'Beagle');
  });

  testWidgets(
      'Edit Pet Change Image tiered Bird flow: rejects < 50% top-3, leaves empty with note when #1 < 70%, and auto-fills when #1 >= 70%',
      (tester) async {
    final pendingDog = PetResponse.fromJson({
      'pet_id': '405',
      'donor_id': '10',
      'name': 'Kiwi',
      'animal_id': '1',
      'animal': 'Dog',
      'breed_id': '11',
      'breed': 'Beagle',
      'age': 1,
      'gender': 'Male',
      'description': 'Pending listing',
      'image': '/uploads/dog.jpg',
      'is_approved': 'Pending',
      'is_live': false,
    });

    petAdminViewModel.setPet(pendingDog);

    await tester.pumpWidget(
      ChangeNotifierProvider<PetAdminViewModel>.value(
        value: petAdminViewModel,
        child: MaterialApp(
          home: PetEditModal(
            key: const ValueKey('pending-bird-edit'),
            pet: pendingDog,
          ),
        ),
      ),
    );
    await tester.pump();

    // Low-confidence bird image (< 50% top-3 sum) must be rejected
    petAdminViewModel.recognizePhotoOverride = (_) async => {
          'species': 'bird',
          'species_confident': false,
          'status': 'uncertain',
          'candidates': [
            {'label': 'Macaw', 'species': 'bird', 'score': 0.31},
          ],
        };
    final blurryBird = XFile.fromData(
      Uint8List.fromList([1, 2, 3, 4]),
      name: 'blurry_bird.jpg',
    );
    final rejectErr =
        await petAdminViewModel.validateAndSelectImage(blurryBird);
    expect(rejectErr, PetViewModel.unclearPhotoDialogMessage);
    expect(petAdminViewModel.pet!.animal, 'Dog');
    expect(petAdminViewModel.pet!.breed, 'Beagle');

    // Confident bird image (top-3 >= 50%, #1 < 70%) locks Bird, shows inline note, and leaves breed empty
    petAdminViewModel.recognizePhotoOverride = (_) async => {
          'model_version': 'imagenet-mobilenetv2-birds-v1',
          'species': 'bird',
          'species_confident': true,
          'status': 'uncertain',
          'candidates': [
            {'label': 'Budgerigar', 'species': 'bird', 'score': 0.34},
            {'label': 'Lorikeet', 'species': 'bird', 'score': 0.22},
          ],
          'note':
              'Limited bird species coverage from ImageNet; varieties and ancestry are not identified. Scores are model outputs, not verified probabilities.',
          'recognition_token': 'edit-bird-token',
        };
    final clearBird = XFile.fromData(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      ),
      name: 'clear_bird.jpg',
    );
    final birdErr = await petAdminViewModel.validateAndSelectImage(clearBird);
    expect(birdErr, isNull);
    await tester.pump();

    expect(petAdminViewModel.pet!.animal, 'Bird');
    expect(petAdminViewModel.pet!.animalId, '3');
    expect(petAdminViewModel.isAnimalTypeLockedByAi, isTrue);
    expect(petAdminViewModel.isAnimalTypeDisabled, isTrue);
    expect(petAdminViewModel.isBreedDisabled, isFalse);
    expect(petAdminViewModel.pet!.breed, isNull);
    expect(find.text('Verified from photo by AI'), findsOneWidget);
    expect(
      find.text(
        'Limited bird species coverage from ImageNet; please select the bird variety manually below.',
      ),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);

    // Breed picker filters strictly to Bird breeds
    dialog.nextSelectIndex = 0; // Parakeet
    await petAdminViewModel.getBreeds();
    expect(dialog.lastSelectItems, contains('Parakeet'));
    expect(dialog.lastSelectItems, contains('Cockatiel'));
    expect(dialog.lastSelectItems, isNot(contains('Beagle')));
    expect(dialog.lastSelectItems, isNot(contains('Persian')));
    expect(petAdminViewModel.pet!.breed, 'Parakeet');

    // High-confidence bird image (#1 >= 70%) auto-fills Grey Parrot and hides manual-selection note
    petAdminViewModel.recognizePhotoOverride = (_) async => {
          'model_version': 'imagenet-mobilenetv2-birds-v1',
          'species': 'bird',
          'species_confident': true,
          'status': 'suggested',
          'candidates': [
            {'label': 'Grey Parrot', 'species': 'bird', 'score': 0.997},
          ],
          'recognition_token': 'edit-bird-high-token',
        };
    final greyParrotErr =
        await petAdminViewModel.validateAndSelectImage(clearBird);
    expect(greyParrotErr, isNull);
    await tester.pump();

    expect(petAdminViewModel.pet!.animal, 'Bird');
    expect(petAdminViewModel.pet!.breed, 'Grey Parrot');
    expect(petAdminViewModel.shouldShowBirdCoverageNote, isFalse);
    expect(
      find.text(
        'Limited bird species coverage from ImageNet; please select the bird variety manually below.',
      ),
      findsNothing,
    );
  });

  testWidgets(
      'Add Pet does not show premature Breed/Animal validation errors on Bird photo upload and resets errors on remove image',
      (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<PetViewModel>.value(
        value: petViewModel,
        child: const MaterialApp(
          home: PetPage(),
        ),
      ),
    );
    await tester.pump();

    // Upload a < 70% Bird photo (Breed Type stays empty)
    petViewModel.recognizePhotoOverride = (_) async => {
          'species': 'bird',
          'species_confident': true,
          'candidates': [
            {'label': 'Lorikeet', 'species': 'bird', 'score': 0.58},
          ],
          'recognition_token': 'bird-val-token',
        };
    final birdPhoto = XFile.fromData(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      ),
      name: 'bird.jpg',
    );
    expect(await petViewModel.analyzePhotoAndApply(birdPhoto), isNull);
    await tester.pump();

    // No premature validation errors after uploading a Bird photo with empty Breed
    expect(find.text('Enter Animal Type Please'), findsNothing);
    expect(find.text('Enter Animal Breed Please'), findsNothing);

    // Tapping Add pet without selecting a breed triggers Breed validation error
    final addPetFinder = find.text('Add pet');
    await tester.ensureVisible(addPetFinder);
    await tester.tap(addPetFinder);
    await tester.pump();
    expect(find.text('Enter Animal Breed Please'), findsOneWidget);

    // Tapping the delete/trash icon removes the photo and resets stale field errors immediately
    final deleteFinder = find.byIcon(Icons.delete);
    await tester.ensureVisible(deleteFinder);
    await tester.tap(deleteFinder);
    await tester.pump();

    expect(petViewModel.hasPhoto, isFalse);
    expect(find.text('Enter Animal Type Please'), findsNothing);
    expect(find.text('Enter Animal Breed Please'), findsNothing);
  });
}
