import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:petadoption/custom_widgets/pet_photo_download_button.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/viewModel/home_view_model.dart';
import 'package:petadoption/views/home_page.dart';

class ListingHome extends HomeViewModel {
  ListingHome() {
    filteredPets = [
      PetResponse(
          petId: 'test',
          name: 'Alexa',
          breed: 'Boxer',
          age: 12,
          gender: 'Male',
          isApproved: 'Approved',
          isLive: true,
          status: 'available')
    ];
  }
  @override
  String get userRole => 'Donor';
  @override
  bool get isSignedIn => true;
  @override
  Future<void> getPets() async {}
}

class LayoutAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key.endsWith('.png')) {
      final bytes = base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aXs8AAAAASUVORK5CYII=');
      return ByteData.sublistView(bytes);
    }
    if (key.endsWith('AssetManifest.bin')) {
      return const StandardMessageCodec().encodeMessage(<String, dynamic>{})!;
    }
    if (key.endsWith('AssetManifest.bin.json')) {
      final bytes =
          const StandardMessageCodec().encodeMessage(<String, dynamic>{})!;
      return ByteData.sublistView(Uint8List.fromList(utf8.encode(jsonEncode(
          base64Encode(bytes.buffer
              .asUint8List(bytes.offsetInBytes, bytes.lengthInBytes))))));
    }
    return ByteData.sublistView(Uint8List.fromList(utf8.encode('[]')));
  }
}

void main() {
  test('publication comes from is_live, never the adoption status', () {
    for (final value in [true, 1, '1', 'true']) {
      expect(
          PetResponse.fromJson({
            'is_live': value,
            'is_approved': 'Approved',
            'status': 'available'
          }).isAvailable,
          isTrue);
    }
    for (final value in [false, 0, '0', 'false', null]) {
      expect(
          PetResponse.fromJson({
            'is_live': value,
            'is_approved': 'Approved',
            'status': 'available'
          }).isAvailable,
          isFalse);
    }
    expect(
        PetResponse(isApproved: 'Pending', isLive: true, status: 'available')
            .isAvailable,
        isFalse);
    expect(
        PetResponse(isApproved: 'Approved', isLive: true, status: 'adopted')
            .isAvailable,
        isFalse);
  });
  for (final width in [320.0, 390.0, 632.0]) {
    testWidgets('home cards fit at width $width with larger text',
        (tester) async {
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        // Keep browser layout failures visible even on SDK test-server failures.
        print('LISTING_LAYOUT_ERROR: ${details.exceptionAsString()}');
        previous?.call(details);
      };
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 700);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      if (!locator.isRegistered<GlobalService>()) {
        locator.registerSingleton<GlobalService>(GlobalService());
        addTearDown(() => locator.reset());
      }
      final vm = ListingHome();
      await tester.pumpWidget(ChangeNotifierProvider<HomeViewModel>.value(
          value: vm,
          child: MaterialApp(
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(1.3)),
                  child: child!),
              home: DefaultAssetBundle(
                  bundle: LayoutAssets(), child: HomePage()))));
      await tester.pump();
      expect(find.text('Alexa'), findsOneWidget);
      expect(tester.takeException(), isNull);
      vm.toggleSearch();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      vm.dispose();
      FlutterError.onError = previous;
    });
  }
  const imageUrl = String.fromEnvironment('IMAGE_TEST_URL');
  testWidgets('download is hidden for missing photos or unavailable pets', (tester) async {
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Column(children:[
      PetPhotoDownloadButton(pet:PetResponse(isApproved:'Approved',isLive:true,status:'available')),
      PetPhotoDownloadButton(pet:PetResponse(image:'https://example.com/photo.png',isApproved:'Pending',isLive:false)),
    ]))));
    expect(find.byTooltip('Download pet photo'),findsNothing);
  });
  testWidgets('adopter photo button downloads without opening the parent card', (tester) async {
    var parentOpened=false;
    final pet=PetResponse(petId:'46',name:'Alexa',image:imageUrl,
      isApproved:'Approved',isLive:true,status:'available');
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:InkWell(
      onTap:()=>parentOpened=true,child:PetPhotoDownloadButton(pet:pet)))));
    await tester.tap(find.byTooltip('Download pet photo'));
    for(var i=0;i<30;i++) {
      await tester.runAsync(()=>Future<void>.delayed(const Duration(milliseconds:100)));
      await tester.pump(const Duration(milliseconds:100));
      if(find.text('Image download started. Check your browser downloads.').evaluate().isNotEmpty)break;
    }
    expect(parentOpened,isFalse);
    expect(find.text('Image download started. Check your browser downloads.'),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds:31));
  },skip:imageUrl.isEmpty);
  testWidgets('uploaded pet photo decodes using the shared image widget',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body:
                AppNetworkImage(imageUrl: imageUrl, width: 200, height: 200))));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      final raw = tester.widgetList<RawImage>(find.byType(RawImage));
      if (raw.any((image) => image.image != null)) return;
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
    }
    fail('Uploaded image did not decode');
  }, skip: imageUrl.isEmpty);
}
