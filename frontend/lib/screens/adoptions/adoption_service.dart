import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../helpers/locator.dart';
import '../../services/http_service.dart';
import 'my_adoption_model.dart';

class AdoptionService {
  HttpService get _http => locator<HttpService>();

  /// Fetches all adoptions and requests for the logged-in user
  Future<List<MyAdoptionItem>> fetchMyAdoptions() async {
    try {
      final res = await _http.getData('api/adoptions/my-adoptions');
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = json.decode(res.body);
        if (body['success'] == true && body['data'] is List) {
          final list = (body['data'] as List)
              .map((item) =>
                  MyAdoptionItem.fromJson(Map<String, dynamic>.from(item)))
              .toList();
          return list;
        }
      }
    } catch (e) {
      debugPrint('Error fetching my adoptions: $e');
    }
    return [];
  }
}
