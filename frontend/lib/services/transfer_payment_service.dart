import 'dart:convert';
import 'package:http/http.dart' as http;
import '../helpers/locator.dart';
import 'http_service.dart';

class TransferPaymentService {
  static Future<List<dynamic>> recipients() async =>
      decode(await api.getData('api/transfer-payments/recipients')) as List;
  static HttpService get api => locator<HttpService>();
  static dynamic decode(http.Response response) {
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (body['success'] != true) {
      throw StateError(body['message'] ?? 'Payment request failed');
    }
    return body['data'];
  }

  static Future<
      List<dynamic>> list(String? meetupId) async => decode(await api.getData(
          'api/transfer-payments${meetupId == null ? '' : '?meetup_id=$meetupId'}'))
      as List;
  static Future<void> create(Map<String, dynamic> body) async {
    decode(await api.postData('api/transfer-payments', body));
  }

  static Future<void> receipt(String id, String path, String reference) async {
    final response = await api.uploadImage('api/transfer-payments/$id/receipt',
        {'transaction_reference': reference}, path);
    decode(await http.Response.fromStream(response));
  }

  static Future<void> review(String id, String status, {String? reason}) async {
    decode(await api.postData('api/transfer-payments/$id/review', {
      'status': status,
      'rejection_reason': reason,
      'confirmed_funds_received': status == 'Verified'
    }));
  }
}
