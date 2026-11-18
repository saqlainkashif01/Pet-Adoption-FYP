import 'dart:convert';
import 'http_service.dart';
import '../models/adopter_preference_model.dart';
import '../helpers/locator.dart';

class PreferenceService {
  static HttpService get _http => locator<HttpService>();

  /// Save or update the questionnaire.
  static Future<Map<String, dynamic>> save(AdopterPreference pref) async {
    final res = await _http.postData('api/preference', pref.toJson());
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Fetch existing preferences.
  static Future<Map<String, dynamic>> fetch() async {
    final res = await _http.getData('api/preference');
    return jsonDecode(res.body) as Map<String, dynamic>;
  }
}
