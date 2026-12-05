import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../helpers/locator.dart';
import '../../services/http_service.dart';
import 'welfare_checkup_model.dart';

class WelfareService {
  HttpService get _http => locator<HttpService>();

  /// Fetches scheduled & submitted checkups for the logged-in adopter
  Future<List<WelfareCheckup>> fetchMyCheckups() async {
    try {
      final res = await _http.getData('api/welfare/my-checkups');
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = json.decode(res.body);
        if (body['success'] == true && body['data'] is List) {
          final list = (body['data'] as List)
              .map((item) => WelfareCheckup.fromJson(Map<String, dynamic>.from(item)))
              .toList();
          return list;
        }
      }
    } catch (e) {
      debugPrint('Error fetching adopter checkups: $e');
    }
    return [];
  }

  /// Submits an adoption milestone checkup photo, health status, and notes
  Future<WelfareCheckup?> submitCheckup({
    required int checkupId,
    required String healthStatus,
    String? adopterNotes,
    Uint8List? imageBytes,
    String? imagePath,
    String? photoUrl,
  }) async {
    try {
      final fields = <String, dynamic>{
        'health_status': healthStatus,
        'adopter_notes': adopterNotes ?? '',
      };
      if (photoUrl != null && photoUrl.isNotEmpty) {
        fields['photo_url'] = photoUrl;
      }

      if (imageBytes != null || (imagePath != null && imagePath.isNotEmpty)) {
        final streamedRes = await _http.sendMultipartWithImage(
          'POST',
          'api/welfare/checkups/$checkupId/submit',
          fields,
          bytes: imageBytes,
          filePath: imagePath,
          fieldName: 'image',
        );
        final res = await streamedRes.stream.bytesToString();
        final body = json.decode(res);
        if (streamedRes.statusCode >= 200 && streamedRes.statusCode < 300 && body['success'] == true) {
          return WelfareCheckup.fromJson(Map<String, dynamic>.from(body['data']));
        }
      } else {
        final res = await _http.postData(
          'api/welfare/checkups/$checkupId/submit',
          fields,
        );
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final body = json.decode(res.body);
          if (body['success'] == true && body['data'] != null) {
            return WelfareCheckup.fromJson(Map<String, dynamic>.from(body['data']));
          }
        }
      }
    } catch (e) {
      debugPrint('Error submitting welfare checkup: $e');
    }
    return null;
  }

  /// Fetches checkups for Donor / NGO / Admin monitoring
  Future<List<WelfareCheckup>> fetchWelfareMonitor() async {
    try {
      final res = await _http.getData('api/welfare/monitor');
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = json.decode(res.body);
        if (body['success'] == true && body['data'] is List) {
          final list = (body['data'] as List)
              .map((item) => WelfareCheckup.fromJson(Map<String, dynamic>.from(item)))
              .toList();
          return list;
        }
      }
    } catch (e) {
      debugPrint('Error fetching welfare monitor: $e');
    }
    return [];
  }

  /// Allows Donor, NGO, or Admin to review and verify/flag a checkup
  Future<WelfareCheckup?> reviewCheckup({
    required int checkupId,
    required String status,
  }) async {
    try {
      final res = await _http.patchData(
        'api/welfare/checkups/$checkupId/review',
        {'status': status},
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = json.decode(res.body);
        if (body['success'] == true && body['data'] != null) {
          return WelfareCheckup.fromJson(Map<String, dynamic>.from(body['data']));
        }
      }
    } catch (e) {
      debugPrint('Error reviewing checkup: $e');
    }
    return null;
  }

  /// Allows Admin to mark an adopter as 'less_trusted' or restore 'trusted'
  Future<Map<String, dynamic>?> updateAdopterTrustStatus({
    required int userId,
    required String trustStatus,
    String? reason,
  }) async {
    try {
      final res = await _http.patchData(
        'api/admin/users/$userId/trust-status',
        {
          'trust_status': trustStatus,
          if (reason != null && reason.isNotEmpty) 'reason': reason,
        },
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = json.decode(res.body);
        if (body['success'] == true && body['data'] is Map) {
          return Map<String, dynamic>.from(body['data']);
        }
      }
    } catch (e) {
      debugPrint('Error updating adopter trust status: $e');
    }
    return null;
  }
}
