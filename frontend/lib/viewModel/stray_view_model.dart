import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../helpers/locator.dart';
import '../models/response_models/stray_report.dart';
import '../services/global_service.dart';
import '../services/http_service.dart';
import 'base_view_model.dart';

class StrayViewModel extends BaseViewModel {
  HttpService get _httpService => locator<HttpService>();
  GlobalService get _globalService => locator<GlobalService>();

  List<StrayReport> _reports = [];
  List<StrayReport> get reports => _reports;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  double? _selectedRadius;
  double? get selectedRadius => _selectedRadius;

  String _selectedSeverity = 'All';
  String get selectedSeverity => _selectedSeverity;

  double _currentLat = 31.5204;
  double _currentLng = 74.3587;
  double get currentLat => _currentLat;
  double get currentLng => _currentLng;

  void setUserLocation(double lat, double lng) {
    _currentLat = lat;
    _currentLng = lng;
    notifyListeners();
  }

  void setRadius(double? radius) {
    _selectedRadius = radius;
    fetchStrays();
  }

  void setSeverity(String severity) {
    _selectedSeverity = severity;
    notifyListeners();
  }

  List<StrayReport> get filteredReports {
    if (_selectedSeverity == 'All') return _reports;
    return _reports
        .where((r) => r.conditionSeverity.toLowerCase() == _selectedSeverity.toLowerCase())
        .toList();
  }

  int get activeCount => _reports
      .where((r) =>
          (r.status.toLowerCase() == 'reported' ||
              r.status.toLowerCase() == 'claimed') &&
          r.status.toLowerCase() != 'rescued')
      .length;
  int get criticalCount => _reports.where((r) => r.isCritical).length;
  int get claimedCount => _reports.where((r) => r.isClaimed).length;
  int get rescuedCount =>
      _reports.where((r) => r.isRescued || r.isListedForAdoption).length;

  Future<void> fetchStrays({bool includeAll = false}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final queryParams = <String>[
        'lat=$_currentLat',
        'lng=$_currentLng',
        if (_selectedRadius != null) 'radius_km=$_selectedRadius',
        if (includeAll) 'include_all=true',
      ];
      final url = 'api/strays?${queryParams.join('&')}';
      final response = await _httpService.getData(url);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = json.decode(response.body);
        final list = (body['data'] as List? ?? []);
        _reports = list.map((item) => StrayReport.fromJson(item as Map<String, dynamic>)).toList();
      } else {
        final body = json.decode(response.body);
        _errorMessage = body['message'] ?? 'Failed to load stray alerts';
      }
    } catch (e) {
      _errorMessage = 'Network error: ${e.toString()}';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> reportStray({
    required String species,
    String? detectedBreed,
    required String conditionSeverity,
    required String description,
    required double latitude,
    required double longitude,
    String? locationLabel,
    String? photoPath,
    Uint8List? photoBytes,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final fields = <String, dynamic>{
        'species': species,
        if (detectedBreed != null) 'detected_breed': detectedBreed,
        'condition_severity': conditionSeverity,
        'description': description,
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
        if (locationLabel != null) 'location_label': locationLabel,
      };

      dynamic response;
      if (photoPath != null || photoBytes != null) {
        final streamed = await _httpService.sendMultipartWithImage(
          'POST',
          'api/strays',
          fields,
          filePath: photoPath,
          bytes: photoBytes,
          fieldName: 'image',
        );
        final res = await streamed.stream.bytesToString();
        response = json.decode(res);
      } else {
        final res = await _httpService.postData('api/strays', fields);
        response = json.decode(res.body);
      }

      await fetchStrays();

      if (response['success'] == true) {
        return {
          'success': true,
          'merged': response['merged'] == true,
          'report': StrayReport.fromJson(response['report'] as Map<String, dynamic>),
          'message': response['message'] ?? 'Stray reported successfully',
        };
      } else {
        throw StateError(response['message'] ?? 'Failed to submit report');
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> claimRescue(int reportId) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _httpService.patchData('api/strays/$reportId/claim', {});
      final body = json.decode(response.body);
      if (body['success'] == true) {
        await fetchStrays();
        return true;
      } else {
        throw StateError(body['message'] ?? 'Failed to claim rescue custody');
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> claimStray(int reportId) => claimRescue(reportId);

  Future<bool> cancelClaim(int reportId) async {
    _isLoading = true;
    notifyListeners();

    try {
      dynamic response = await _httpService.postData('api/strays/$reportId/cancel-claim', {});
      if (response.statusCode == 404 || response.statusCode == 405) {
        response = await _httpService.patchData('api/strays/$reportId/cancel-claim', {});
      }
      final body = json.decode(response.body);
      if (body['success'] == true) {
        await fetchStrays();
        return true;
      } else {
        throw StateError(body['message'] ?? 'Failed to cancel rescue claim');
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> releaseClaim(int reportId) => cancelClaim(reportId);

  Future<bool> reopenReport(int reportId) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _httpService.postData('api/strays/$reportId/reopen', {});
      final body = json.decode(response.body);
      if (body['success'] == true) {
        await fetchStrays();
        return true;
      } else {
        throw StateError(body['message'] ?? 'Failed to re-open stray alert');
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> confirmSighting(
    StrayReport report, {
    String? notes,
  }) async {
    return await reportStray(
      species: report.species,
      detectedBreed: report.detectedBreed,
      conditionSeverity: report.conditionSeverity,
      description: (notes != null && notes.trim().isNotEmpty)
          ? notes.trim()
          : 'Sighting confirmed near reported location by community member.',
      latitude: report.latitude,
      longitude: report.longitude,
      locationLabel: report.locationLabel,
    );
  }

  Future<bool> markRescued(
    int reportId, {
    String? proofFilePath,
    Uint8List? proofBytes,
    String? proofUrl,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final fields = <String, dynamic>{
        if (proofUrl != null) 'rescue_proof_url': proofUrl,
      };

      dynamic response;
      if (proofFilePath != null || proofBytes != null) {
        final streamed = await _httpService.sendMultipartWithImage(
          'PATCH',
          'api/strays/$reportId/rescue',
          fields,
          filePath: proofFilePath,
          bytes: proofBytes,
          fieldName: 'image',
        );
        final res = await streamed.stream.bytesToString();
        response = json.decode(res);
      } else {
        final res = await _httpService.patchData('api/strays/$reportId/rescue', fields);
        response = json.decode(res.body);
      }

      if (response['success'] == true) {
        await fetchStrays();
        return true;
      } else {
        throw StateError(response['message'] ?? 'Failed to mark as rescued');
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> convertToAdoption(
    int reportId, {
    String? name,
    String? age,
    String? gender,
    String? description,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _httpService.postData(
        'api/strays/$reportId/convert-to-adoption',
        {
          if (name != null) 'name': name,
          if (age != null) 'age': age,
          if (gender != null) 'gender': gender,
          if (description != null) 'description': description,
        },
      );
      final body = json.decode(response.body);
      if (body['success'] == true) {
        await fetchStrays();
        return true;
      } else {
        throw StateError(body['message'] ?? 'Failed to convert stray to adoption listing');
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> adminClose(int reportId) async {
    try {
      final response = await _httpService.patchData('api/strays/$reportId/admin-close', {});
      final body = json.decode(response.body);
      if (body['success'] == true) {
        await fetchStrays(includeAll: true);
        return true;
      } else {
        throw StateError(body['message'] ?? 'Failed to close report');
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<bool> dismissReport(int reportId) async {
    try {
      final response = await _httpService.patchData('api/strays/$reportId/dismiss', {});
      final body = json.decode(response.body);
      if (body['success'] == true) {
        await fetchStrays(includeAll: true);
        return true;
      } else {
        throw StateError(body['message'] ?? 'Failed to dismiss report');
      }
    } catch (e) {
      rethrow;
    }
  }

  String? get currentUserEmail => _globalService.getuser()?.email;
  String? get currentUserId => _globalService.getuser()?.userId;

  bool isCurrentUserClaimant(StrayReport report) {
    final uid = currentUserId?.trim();
    if (uid != null && uid.isNotEmpty && report.claimedBy != null && report.claimedBy!.trim().isNotEmpty) {
      if (report.claimedBy!.trim() == uid) return true;
    }
    final email = currentUserEmail?.trim().toLowerCase();
    final claimant = report.claimedByEmail?.trim().toLowerCase();
    return email != null && email.isNotEmpty && email == claimant;
  }

  bool isCurrentUserReporter(StrayReport report) {
    final uid = currentUserId?.trim();
    if (uid != null && uid.isNotEmpty && report.reporterId != null) {
      if (report.reporterId.toString() == uid) return true;
    }
    final email = currentUserEmail?.trim().toLowerCase();
    final reporter = report.reporterEmail.trim().toLowerCase();
    return email != null && email.isNotEmpty && email == reporter;
  }
}
