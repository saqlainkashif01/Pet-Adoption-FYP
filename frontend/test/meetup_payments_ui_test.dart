import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/custom_widgets/os_map_picker.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/http_service.dart';
import 'package:petadoption/viewModel/detail_view_model.dart';
import 'package:petadoption/views/modals/detail_modal.dart';
import 'package:petadoption/views/transfer_payments.dart';
import 'listing_visibility_test.dart' show LayoutAssets;

class PlaceAndPaymentHttp extends HttpService {
 String? searchQuery;
 List<Map<String,dynamic>> requests=[];
 Map<String,dynamic>? submitted;
 final row=<String,dynamic>{'request_id':'1','meetup_id':'1','pet_name':'Pet','amount':1000,
   'donor_name':'Donor','adopter_name':'Adopter','account_title':'Recipient','account_number':'TEST ACCOUNT',
   'bank_name':'Test bank','method':'bank','status':'Requested'};
 @override
 Future<dynamic> getData(String endpoint) async {
  if(endpoint=='api/transfer-payments/recipients')return http.Response(jsonEncode({'success':true,'data':[{'user_id':'1','name':'Adopter'}]}),200);
  if(endpoint.startsWith('api/locations')){searchQuery=endpoint;return http.Response(jsonEncode({'success':true,'data':[
   {'address':'Mozang, Lahore, Pakistan','latitude':31.553745,'longitude':74.3141492}]}),200);}
  return http.Response(jsonEncode({'success':true,'data':requests}),200);
 }
 @override
 Future<dynamic> postData(String endpoint,Map<String,dynamic>? data,{Map<String,String>? customHeaders}) async {
  submitted=data;
  if(endpoint.endsWith('/review')){requests=[{...row,'status':data!['status']}];}
  else{requests=[{...row,...?data}];}
  return http.Response(jsonEncode({'success':true,'data':requests.first}),200);
 }
}
class TileFixture extends TileProvider {
 @override
 ImageProvider getImage(TileCoordinates coordinates,TileLayer options)=>MemoryImage(base64Decode(
   'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aXs8AAAAASUVORK5CYII='));
}
class DetailFixture extends DetailViewModel {
 DetailFixture(){user=User(userId:'2',name:'Donor');}
 @override
 Future<void> getData(PetResponse pet) async {this.pet=pet;}
}
void main(){
 late PlaceAndPaymentHttp api;late GlobalService global;
 setUp((){api=PlaceAndPaymentHttp();global=GlobalService()..setuser(User(userId:'1',role:'Adopter'));
  locator.registerSingleton<HttpService>(api);locator.registerSingleton<GlobalService>(global);});
 tearDown(()=>locator.reset());
 testWidgets('Enter searches a place and relocates its marker', (tester) async {
  tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(650,1100);
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home:OSMMapPickerScreen(latitude:0,longitude:0,tileProvider:TileFixture())));
  await tester.pump();await tester.enterText(find.byType(TextField),'Mozang Lahore');
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
  expect(Uri.parse(api.searchQuery!).queryParameters['q'],'Mozang Lahore');
  final layer=tester.widget<MarkerLayer>(find.byType(MarkerLayer));
  expect(layer.markers.single.point.latitude,31.553745);
  expect(layer.markers.single.point.longitude,74.3141492);
  expect(find.text('Mozang, Lahore, Pakistan'),findsWidgets);
  expect(tester.takeException(),isNull);
 });
 testWidgets('saved-pet details have a local Material for expansion tiles', (tester) async {
  tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(650,1100);
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  final vm=DetailFixture();
  final pet=PetResponse(petId:'1',donorId:'2',name:'Pet',ownerName:'Donor',breed:'Boxer',age:2,gender:'Male',animal:'Dog');
  await tester.pumpWidget(ChangeNotifierProvider<DetailViewModel>.value(value:vm,
   child:MaterialApp(home:DefaultAssetBundle(bundle:LayoutAssets(),child:DetailModal(pet:pet)))));
  await tester.pump();
  expect(find.text('Care & lifestyle'),findsOneWidget);
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox.shrink());vm.dispose();
 });
 testWidgets('adopter sees payment instructions without admin verification controls', (tester) async {
  api.requests=[api.row];
  await tester.pumpWidget(const MaterialApp(home:TransferPaymentsPage()));await tester.pumpAndSettle();
  expect(find.textContaining('Recipient: Recipient'),findsOneWidget);
  expect(find.text('Submit payment receipt'),findsOneWidget);
  expect(find.text('Verify funds received'),findsNothing);
  expect(find.text('Send payment request'),findsNothing);
 });
 testWidgets('admin must confirm funds before verifying a submitted transfer', (tester) async {
  global.setuser(User(userId:'3',role:'Admin'));api.requests=[{...api.row,'status':'Submitted'}];
  await tester.pumpWidget(const MaterialApp(home:TransferPaymentsPage()));await tester.pumpAndSettle();
  await tester.tap(find.text('Verify funds received'));await tester.pumpAndSettle();
  expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton,'Verify payment')).onPressed,isNull);
  await tester.tap(find.byType(CheckboxListTile));await tester.pumpAndSettle();
  await tester.tap(find.text('Verify payment'));await tester.pumpAndSettle();
  expect(api.submitted?['confirmed_funds_received'],isTrue);
  expect(find.text('Status: Verified'),findsOneWidget);
 });
 testWidgets('donor can create a payment request with recipient details', (tester) async {
  global.setuser(User(userId:'2',role:'Donor'));
  await tester.pumpWidget(MaterialApp(home:TransferPaymentsPage(meetup:Meetup(meetupId:'1',adopterId:'1'))));await tester.pumpAndSettle();
  await tester.tap(find.text('Send payment request'));await tester.pumpAndSettle();
  Future<void> fill(String label,String text) async {
   final field=find.byWidgetPredicate((w)=>w is TextField&&w.decoration?.labelText==label);
   await tester.ensureVisible(field);await tester.enterText(field,text);
  }
  await fill('Amount (PKR)','1500');await fill('Recipient account title','Recipient');
  await fill('Account / IBAN / wallet number','TEST ACCOUNT');await fill('Bank or wallet provider name','Test bank');
  await tester.tap(find.descendant(of:find.byType(AlertDialog),matching:find.widgetWithText(FilledButton,'Send payment request')));await tester.pumpAndSettle();
  expect(api.submitted?['amount'],1500);expect(api.submitted?['meetup_id'],'1');
  expect(find.text('Status: Requested'),findsOneWidget);
 });
}
