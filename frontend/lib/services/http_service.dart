import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:petadoption/services/pref_service.dart';
import 'package:petadoption/helpers/constants.dart';

import '../helpers/locator.dart';

class HttpService {
  PrefService get _prefService => locator<PrefService>();

  final headers = {
    "Content-Type": "application/json",
    "WLID": "94DE1528-DE42-498A-A07E-4A458E97240E",
    if (!kIsWeb) "User-Agent": "PetAdoptionFYP/1.0",
  };

  HttpService() {
    // Print config when created
    printApiConfig();
  }

  Future<void>? _refreshInFlight;

  Future<void> _refreshSessionIfNeeded() async {
    if (!await _prefService.getBool(PrefKey.isLoggedIn)) return;
    final expiry =
        DateTime.tryParse(await _prefService.getString(PrefKey.tokenExpiresIn));
    if (expiry != null &&
        expiry.isAfter(DateTime.now().add(const Duration(seconds: 60)))) {
      return;
    }
    final token = await _prefService.getString(PrefKey.refreshToken);
    if (token.isEmpty) return;
    final response = await http
        .post(Uri.parse(await _buildUrl('api/users/token')),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'RefreshToken': token}))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 401) {
      await _prefService.setBool(PrefKey.isLoggedIn, false);
      await _prefService.setString(PrefKey.token, '');
      await _prefService.setString(PrefKey.refreshToken, '');
      throw StateError('Your session has expired. Sign in again.');
    }
    if (response.statusCode != 200) {
      throw StateError(
          'Could not renew your session. Check your connection and try again.');
    }
    final data = jsonDecode(response.body)['data'] as Map<String, dynamic>;
    await _prefService.setString(PrefKey.token, data['accessToken'] as String);
    await _prefService.setString(
        PrefKey.refreshToken, data['refreshToken'] as String);
    await _prefService.setString(
        PrefKey.tokenExpiresIn,
        DateTime.now()
            .add(Duration(
                seconds: int.tryParse(data['expiresIn'].toString()) ?? 3600))
            .toIso8601String());
    await _prefService.setString(
        PrefKey.tokenStartTime, DateTime.now().toIso8601String());
  }

  Future<Map<String, String>> _getHeaders({bool refreshSession = true}) async {
    if (refreshSession) {
      _refreshInFlight ??= _refreshSessionIfNeeded();
      try {
        await _refreshInFlight;
      } finally {
        _refreshInFlight = null;
      }
    }
    final Map<String, String> currentHeaders = Map.from(headers);
    final token = await _prefService.getString(PrefKey.token);
    if (token.isNotEmpty) {
      currentHeaders["Authorization"] = "Bearer $token";
    }
    return currentHeaders;
  }

  static bool _hasProbedHost = false;

  Future<void> _autoDiscoverMobileHost() async {
    if (kIsWeb || _hasProbedHost || API_URL_DEFINE.isNotEmpty) return;
    _hasProbedHost = true;
    final candidates = [
      EMULATOR_URL,
      LAN_PHONE_URL,
      LOCAL_DEVICE_URL,
    ];
    for (final host in candidates) {
      try {
        final res = await http
            .get(Uri.parse('$host/api'))
            .timeout(const Duration(milliseconds: 1500));
        if (res.statusCode == 200) {
          debugPrint("✅ Auto-discovered active backend host: $host");
          setDiscoveredHost(host);
          return;
        }
      } catch (_) {}
    }
  }

  Future<String> _buildUrl(String endpoint) async {
    if (!kIsWeb && discoveredHost == null && API_URL_DEFINE.isEmpty && !_hasProbedHost) {
      await _autoDiscoverMobileHost();
    }
    String baseUrl = server_url; // Uses your updated IP or Tunnel URL

    final cleanBase = baseUrl.trim();
    final fullUrl = cleanBase.endsWith('/')
        ? '$cleanBase$endpoint'
        : '$cleanBase/$endpoint';
    debugPrint("🌐 Built URL: $fullUrl");
    return fullUrl;
  }

  // --- GET DATA ---
  Future<dynamic> getData(String endpoint) async {
    final requestHeaders = await _getHeaders();
    final url = await _buildUrl(endpoint);
    debugPrint("📡 SENDING GET TO: $url");

    try {
      final response = await http
          .get(Uri.parse(url), headers: requestHeaders)
          .timeout(const Duration(minutes: 1));
      debugPrint("📡 RESPONSE STATUS: ${response.statusCode}");
      return response;
    } catch (e) {
      debugPrint("❌ GET ERROR: $e");
      rethrow;
    }
  }

  // --- POST DATA ---
  Future<dynamic> postData(String endpoint, Map<String, dynamic>? data,
      {Map<String, String>? customHeaders}) async {
    final requestHeaders = customHeaders ??
        await _getHeaders(
            refreshSession: ![
          'api/users/',
          'api/users',
          'api/users/login',
          'api/users/token',
          'api/users/logout',
          'api/auth/check-availability'
        ].contains(endpoint));
    final url = await _buildUrl(endpoint);

    debugPrint("📡 SENDING POST TO: $url");

    try {
      final response = await http
          .post(
            Uri.parse(url),
            body: data != null ? json.encode(data) : null,
            headers: requestHeaders,
          )
          .timeout(const Duration(minutes: 1));
      debugPrint("📡 RESPONSE STATUS: ${response.statusCode}");
      return response;
    } catch (e) {
      debugPrint("❌ POST ERROR: $e");
      rethrow;
    }
  }

  // --- PATCH DATA ---
  Future<dynamic> patchData(String endpoint, Map<String, dynamic>? data) async {
    final requestHeaders = await _getHeaders();
    final url = await _buildUrl(endpoint);

    try {
      final response = await http
          .patch(
            Uri.parse(url),
            body: json.encode(data),
            headers: requestHeaders,
          )
          .timeout(const Duration(minutes: 1));
      return response;
    } catch (e) {
      debugPrint("❌ PATCH ERROR: $e");
      rethrow;
    }
  }

  // --- POST LIST DATA ---
  Future<dynamic> postListData(
      String endpoint, List<Map<String, dynamic>>? data) async {
    final requestHeaders = await _getHeaders();
    final url = await _buildUrl(endpoint);

    try {
      final response = await http
          .post(
            Uri.parse(url),
            body: json.encode(data),
            headers: requestHeaders,
          )
          .timeout(const Duration(minutes: 1));
      return response;
    } catch (e) {
      debugPrint("❌ POST LIST ERROR: $e");
      rethrow;
    }
  }

  // --- PUT DATA ---
  Future<dynamic> putData(String endpoint, Map<String, dynamic>? data) async {
    final requestHeaders = await _getHeaders();
    final url = await _buildUrl(endpoint);

    try {
      final response = await http
          .put(
            Uri.parse(url),
            body: json.encode(data),
            headers: requestHeaders,
          )
          .timeout(const Duration(minutes: 1));
      return response;
    } catch (e) {
      debugPrint("❌ PUT ERROR: $e");
      rethrow;
    }
  }

  // --- DELETE DATA ---
  Future<dynamic> deleteData(
      String endpoint, Map<String, dynamic>? data) async {
    final requestHeaders = await _getHeaders();
    final url = await _buildUrl(endpoint);

    try {
      final response = await http
          .delete(Uri.parse(url),
              body: data == null ? null : json.encode(data),
              headers: requestHeaders)
          .timeout(const Duration(minutes: 1));
      return response;
    } catch (e) {
      debugPrint("❌ DELETE ERROR: $e");
      rethrow;
    }
  }

  // --- UPLOAD SINGLE IMAGE ---
  Future<http.StreamedResponse> uploadImage(
      String endpoint, Map<String, String> fields, String filePath) async {
    return sendMultipartWithImage('POST', endpoint, fields, filePath: filePath);
  }

  Future<http.StreamedResponse> sendMultipartWithImage(
    String method,
    String endpoint,
    Map<String, dynamic> fields, {
    String? filePath,
    Uint8List? bytes,
    String fieldName = 'image',
  }) async {
    final url = await _buildUrl(endpoint);
    final request = http.MultipartRequest(method, Uri.parse(url));

    final requestHeaders = await _getHeaders();
    requestHeaders.remove("Content-Type");
    request.headers.addAll(requestHeaders);

    fields.forEach((key, value) {
      if (value == null) return;
      request.fields[key] =
          (value is Map || value is List) ? json.encode(value) : value.toString();
    });

    if (bytes != null) {
      request.files.add(_imagePartFromBytes(fieldName, bytes));
    } else if (filePath != null && filePath.isNotEmpty) {
      request.files.add(await _imagePart(fieldName, filePath));
    }

    debugPrint("📡 SENDING $method MULTIPART TO: $url");
    return await request.send().timeout(const Duration(seconds: 45));
  }

  // --- UPLOAD MULTIPLE IMAGES ---
  Future<http.StreamedResponse> uploadMultipleImages(
    String endpoint,
    Map<String, String> fields,
    Map<String, String> filePaths,
  ) async {
    final url = await _buildUrl(endpoint);
    final request = http.MultipartRequest('POST', Uri.parse(url));

    final requestHeaders = await _getHeaders();
    requestHeaders.remove("Content-Type");
    request.headers.addAll(requestHeaders);

    request.fields.addAll(fields);

    for (final entry in filePaths.entries) {
      request.files.add(
        await _imagePart(entry.key, entry.value),
      );
    }

    debugPrint("📡 UPLOADING MULTIPLE IMAGES TO: $url");
    return await request.send().timeout(const Duration(seconds: 45));
  }

  Future<http.MultipartFile> _imagePart(String field, String path) async {
    if (!kIsWeb) return http.MultipartFile.fromPath(field, path);
    final bytes = await XFile(path).readAsBytes();
    return _imagePartFromBytes(field, bytes);
  }

  http.MultipartFile _imagePartFromBytes(String field, Uint8List bytes) {
    final extension = bytes.length >= 4 && bytes[0] == 0x89 && bytes[1] == 0x50
        ? 'png'
        : bytes.length >= 3 && bytes[0] == 0x47 && bytes[1] == 0x49
            ? 'gif'
            : bytes.length >= 12 && bytes[8] == 0x57 && bytes[9] == 0x45
                ? 'webp'
                : 'jpeg';
    return http.MultipartFile.fromBytes(
      field,
      bytes,
      filename: 'pet.$extension',
      contentType: MediaType('image', extension == 'jpg' ? 'jpeg' : extension),
    );
  }
}
