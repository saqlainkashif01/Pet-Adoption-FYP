import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:petadoption/custom_widgets/app_back_button.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/api_status.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/request_models/favourite.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/favourite_viewmodel.dart';
import 'package:petadoption/viewModel/detail_view_model.dart';
import 'package:petadoption/viewModel/profile_view_model.dart';
import 'package:petadoption/viewModel/search_view_model.dart';
import 'package:petadoption/viewModel/admin_view_models/pet_admin_view_model.dart';
import 'package:petadoption/models/request_models/delete_user.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/views/favourite_page.dart';
import 'package:petadoption/views/profile_page.dart';
import 'package:petadoption/views/search_page.dart';
import 'package:petadoption/views/modals/detail_modal.dart';

final pet=PetResponse(petId:'10',donorId:'2',name:'Alexa',ownerName:'Pet Donor',
  breed:'Boxer',animal:'Dog',gender:'Male',age:12,isApproved:'Approved',isLive:true,status:'available',image:'https://example.com/alexa.jpg');
class FavouriteApi implements IAPIService {
  bool saved=true,failDelete=false;
  int updateCalls=0;
  Map<String,dynamic> get row=>{'fav_id':'4','pet_id':'10','user_id':'1','pet':pet.toJson()};
  @override
  Future<ApiStatus> getFavourite(Favourite request) async=>ApiStatus(errorCode:'PA0004',data:saved?[row]:[]);
  @override
  Future<ApiStatus> addFavourite(Favourite request) async {saved=true;return ApiStatus(errorCode:'PA0004',data:row);}
  @override
  Future<ApiStatus> deleteFavourite(Favourite request) async {
    if(failDelete)return ApiStatus(errorCode:'PA0006',data:{'message':'Failed'});
    saved=false;return ApiStatus(errorCode:'PA0004',data:{'pet_id':'10'});
  }
  @override
  Future<ApiStatus> updatePet(PetResponse request) async {updateCalls++;return ApiStatus(errorCode:'PA0006',data:{'message':'Denied'});}
  @override
  Future<ApiStatus> getPets({double? lat, double? lng}) async => ApiStatus(errorCode: 'PA0004', data: [pet.toJson()]);
  @override
  Future<ApiStatus> getAnimalType() async => ApiStatus(errorCode: 'PA0004', data: []);
  Future<ApiStatus> getAnimals() async => ApiStatus(errorCode: 'PA0004', data: []);
  Future<ApiStatus> getBreeds() async => ApiStatus(errorCode: 'PA0004', data: []);
  @override
  Future<ApiStatus> userInfoById(SingleUser user) async => ApiStatus(
      errorCode: 'PA0004',
      data: {'user_id': user.userId, 'name': 'Adopter', 'role': 'Adopter'});
  @override
  Future<ApiStatus> getMeetupsByUserId(Meetup meetup) async =>
      ApiStatus(errorCode: 'PA0004', data: []);
  @override
  Future<ApiStatus> getProfile(SingleUser user) async => ApiStatus(
      errorCode: 'PA0004',
      data: {'name': 'Adopter', 'location': 'Islamabad', 'is_active': true});
  @override
  dynamic noSuchMethod(Invocation invocation)=>super.noSuchMethod(invocation);
}
class DialogFake implements IDialogService {
  final messages=<String>[];
  bool Function()? loading;
  @override
  void showBeautifulToast(String value)=>messages.add(value);
  @override
  Future<bool> showApiError(dynamic value) async {
    expect(loading?.call(),isFalse);
    return false;
  }
  @override
  dynamic noSuchMethod(Invocation invocation)=>super.noSuchMethod(invocation);
}
class NavigationFake extends NavigationService {
  String? route;
  dynamic modal;
  @override
  Future pushModalBottom(String path,{required dynamic data}) async {route=path;modal=data;}
  @override
  Future pushNamed(String path, {dynamic data, TransitionType? args}) async {
    route = path;
    modal = data;
  }
}
class EditorUnderTest extends PetAdminViewModel {
  bool spinning=false;
  @override
  Future<void> loading(bool value,{dynamic loadingText='Loading...'}) async {spinning=value;}
}
class TestSearchVm extends SearchViewModel {
  @override
  Future<void> loading(bool state, {dynamic loadingText = 'Loading...'}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FavouriteApi api;
  late GlobalService global;
  late DialogFake dialog;
  late FavouriteViewmodel favourites;
  setUp(() {
    api=FavouriteApi();global=GlobalService()..setuser(User(userId:'1',role:'Adopter',name:'Adopter'));
    dialog=DialogFake();
    locator.registerSingleton<IAPIService>(api);
    locator.registerSingleton<GlobalService>(global);
    locator.registerSingleton<IDialogService>(dialog);
    locator.registerSingleton<NavigationService>(NavigationFake());
    favourites=FavouriteViewmodel();locator.registerSingleton<FavouriteViewmodel>(favourites);
  });
  tearDown(()=>locator.reset());
  testWidgets('heart removes the saved pet immediately after a successful delete', (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider<FavouriteViewmodel>.value(value:favourites,
      child:MaterialApp(home:FavouritePage())));
    await tester.pumpAndSettle();
    expect(find.text('Alexa'),findsOneWidget);
    expect(tester.widget<Icon>(find.byIcon(Icons.favorite).last).color,Colors.red);
    await tester.tap(find.byTooltip('Remove from favourites'));
    await tester.pumpAndSettle();
    expect(find.text('Alexa'),findsNothing);
    expect(find.text('No favourites found.'),findsOneWidget);
    expect(favourites.isFavourite('10'),isFalse);
  });
  test('detail heart toggles off and failed deletion keeps the pet saved', () async {
    await favourites.getFavourites();
    final detail=DetailViewModel()..pet=pet;
    await detail.removeFavourite();expect(detail.isFavourite,isFalse);
    await detail.addFavourite();expect(detail.isFavourite,isTrue);
    api.failDelete=true;
    await detail.removeFavourite();expect(detail.isFavourite,isTrue);
    expect(dialog.messages,isNotEmpty);
  });
  test('saved pet opens read-only details for adopter', () async {
    await ProfileViewModel().gotopetDetail(pet);
    final nav=locator<NavigationService>() as NavigationFake;
    expect(nav.route,Routes.detail_modal);
    expect(nav.modal,isA<DetailModal>());
  });
  test('adopter cannot invoke pet editor; only owning donor and admin may edit', () async {
    final editor=EditorUnderTest()..setPet(pet);
    expect(editor.canEditPet(pet),isFalse);
    await editor.updatePet('Edited',12,'Description',null);
    expect(api.updateCalls,0);expect(editor.spinning,isFalse);
    global.setuser(User(userId:'3',role:'Donor'));expect(editor.canEditPet(pet),isFalse);
    global.setuser(User(userId:'2',role:'Donor'));expect(editor.canEditPet(pet),isTrue);
    dialog.loading=()=>editor.spinning;
    await editor.updatePet('Edited',12,'Description',null);
    expect(api.updateCalls,1);expect(editor.spinning,isFalse);
    global.setuser(User(userId:'9',role:'Admin'));expect(editor.canEditPet(pet),isTrue);
  });
  testWidgets('Favourites screen displays gradient top header banner without duplicate AppBar', (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider<FavouriteViewmodel>.value(
      value: favourites,
      child: const MaterialApp(home: FavouritePage()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Favourites'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(AppBackButton), findsNothing);
  });
  testWidgets('Favourites screen displays back arrow when navigated onto stack', (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider<FavouriteViewmodel>.value(
      value: favourites,
      child: MaterialApp(
        home: Builder(builder: (ctx) => Scaffold(
          body: ElevatedButton(
            onPressed: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => const FavouritePage())),
            child: const Text('GoToFav'),
          ),
        )),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GoToFav'));
    await tester.pumpAndSettle();
    expect(find.text('Favourites'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(AppBackButton), findsOneWidget);
    await tester.tap(find.byType(AppBackButton));
    await tester.pumpAndSettle();
    expect(find.text('GoToFav'), findsOneWidget);
  });
  testWidgets('Search screen displays gradient top header banner without duplicate AppBar', (tester) async {
    final searchVm = TestSearchVm();
    await tester.pumpWidget(ChangeNotifierProvider<SearchViewModel>.value(
      value: searchVm,
      child: const MaterialApp(home: SearchPage()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Search Pets'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(AppBackButton), findsNothing);
  });
  testWidgets('Search screen displays back arrow when navigated onto stack', (tester) async {
    final searchVm = TestSearchVm();
    await tester.pumpWidget(ChangeNotifierProvider<SearchViewModel>.value(
      value: searchVm,
      child: MaterialApp(
        home: Builder(builder: (ctx) => Scaffold(
          body: ElevatedButton(
            onPressed: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => const SearchPage())),
            child: const Text('GoToSearch'),
          ),
        )),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GoToSearch'));
    await tester.pumpAndSettle();
    expect(find.text('Search Pets'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(AppBackButton), findsOneWidget);
    await tester.tap(find.byType(AppBackButton));
    await tester.pumpAndSettle();
    expect(find.text('GoToSearch'), findsOneWidget);
  });
  testWidgets('Profile screen displays Identity Verification and Payment Requests as white elevated cards below Login and Security', (tester) async {
    final profileVm = ProfileViewModel();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ProfileViewModel>.value(value: profileVm),
        ChangeNotifierProvider<FavouriteViewmodel>.value(value: favourites),
      ],
      child: const MaterialApp(home: ProfilePage()),
    ));
    await tester.pumpAndSettle();

    // Check cards are present
    expect(find.text('Personal Information'), findsOneWidget);
    expect(find.text('Login and Security'), findsOneWidget);
    expect(find.text('Identity Verification'), findsOneWidget);
    expect(find.text('Payment Requests'), findsOneWidget);

    // Check old buttons are not present
    expect(find.text('Payment requests from donors'), findsNothing);
    expect(find.text('My identity verification'), findsNothing);

    // Verify vertical order: Login and Security is above Identity Verification, which is above Payment Requests
    final loginY = tester.getTopLeft(find.text('Login and Security')).dy;
    final idY = tester.getTopLeft(find.text('Identity Verification')).dy;
    final payY = tester.getTopLeft(find.text('Payment Requests')).dy;
    expect(idY, greaterThan(loginY));
    expect(payY, greaterThan(idY));

    // Verify chevron rights are present on the cards
    expect(find.byIcon(Icons.chevron_right), findsNWidgets(2));

    // Verify tapping Identity Verification navigates to userverification
    final nav = locator<NavigationService>() as NavigationFake;
    await tester.ensureVisible(find.text('Identity Verification'));
    await tester.tap(find.text('Identity Verification'));
    await tester.pumpAndSettle();
    expect(nav.route, Routes.userverification);

    // Verify tapping Payment Requests navigates to transferPayments
    await tester.ensureVisible(find.text('Payment Requests'));
    await tester.tap(find.text('Payment Requests'));
    await tester.pumpAndSettle();
    expect(nav.route, Routes.transferPayments);
  });
}
