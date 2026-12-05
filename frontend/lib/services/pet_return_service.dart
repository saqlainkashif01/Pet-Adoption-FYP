import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../helpers/locator.dart';
import '../models/pet_return_model.dart';
import 'http_service.dart';

class PetReturnService {
  HttpService get _http => locator<HttpService>();

  /// Fetch adopter's return/rehoming requests
  Future<List<PetReturnRequest>> fetchMyRequests() async {
    try {
      final res = await _http.getData('api/pet-returns/my');
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = json.decode(res.body);
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((item) => PetReturnRequest.fromJson(Map<String, dynamic>.from(item)))
              .toList();
        }
      }
    } catch (e) {
      debugPrint('Error fetching adopter return requests: $e');
    }
    return [];
  }

  /// Submit return or rehoming request
  Future<Map<String, dynamic>> submitReturnRequest({
    required int petId,
    int? originalAdoptionId,
    required String requestType,
    required String reason,
    required String description,
    String? additionalInfo,
    List<Map<String, dynamic>>? photos,
    Map<String, dynamic>? listingData,
  }) async {
    try {
      final payload = {
        'pet_id': petId,
        if (originalAdoptionId != null) 'original_adoption_id': originalAdoptionId,
        'request_type': requestType,
        'reason': reason,
        'description': description,
        if (additionalInfo != null && additionalInfo.trim().isNotEmpty)
          'additional_info': additionalInfo,
        if (photos != null && photos.isNotEmpty) 'photos': photos,
        if (listingData != null && listingData.isNotEmpty)
          'listing_data': listingData,
      };

      final res = await _http.postData('api/pet-returns', payload);
      final body = json.decode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body['success'] == true) {
        return {
          'success': true,
          'data': body['data'] != null ? PetReturnRequest.fromJson(Map<String, dynamic>.from(body['data'])) : null,
          'message': body['message'] ?? 'Request submitted successfully',
        };
      } else {
        return {
          'success': false,
          'message': body['message'] ?? 'Failed to submit request',
        };
      }
    } catch (e) {
      debugPrint('Error submitting return request: $e');
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }

  /// Update listing info for 'Listing Information Required'
  Future<Map<String, dynamic>> updateListingInfo(
    int requestId,
    Map<String, dynamic> listingData, {
    List<Map<String, dynamic>>? photos,
  }) async {
    try {
      final payload = {
        'listing_data': listingData,
        if (photos != null && photos.isNotEmpty) 'photos': photos,
      };

      final res = await _http.putData('api/pet-returns/$requestId/listing-info', payload);
      final body = json.decode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body['success'] == true) {
        return {
          'success': true,
          'data': body['data'] != null ? PetReturnRequest.fromJson(Map<String, dynamic>.from(body['data'])) : null,
          'message': body['message'] ?? 'Listing updated successfully',
        };
      } else {
        return {
          'success': false,
          'message': body['message'] ?? 'Failed to update listing',
        };
      }
    } catch (e) {
      debugPrint('Error updating listing info: $e');
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }

  /// Fetch donor's return requests
  Future<List<PetReturnRequest>> fetchDonorRequests() async {
    try {
      final res = await _http.getData('api/pet-returns/donor');
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = json.decode(res.body);
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((item) => PetReturnRequest.fromJson(Map<String, dynamic>.from(item)))
              .toList();
        }
      }
    } catch (e) {
      debugPrint('Error fetching donor return requests: $e');
    }
    return [];
  }

  /// Fetch previously donated pets with full adoption & rehoming history
  Future<List<PreviouslyDonatedPetItem>> fetchDonorPreviouslyDonatedPets() async {
    try {
      final res = await _http.getData('api/pet-returns/donor/previously-donated');
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = json.decode(res.body);
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((item) => PreviouslyDonatedPetItem.fromJson(Map<String, dynamic>.from(item)))
              .toList();
        }
      }
    } catch (e) {
      debugPrint('Error fetching previously donated pets: $e');
    }
    return [];
  }

  /// Donor response: accept or decline return request
  Future<Map<String, dynamic>> respondToReturnRequest(
    int requestId, {
    required String response,
    String? note,
  }) async {
    try {
      final payload = {
        'response': response,
        if (note != null && note.trim().isNotEmpty) 'note': note,
      };

      final res = await _http.postData('api/pet-returns/$requestId/donor-response', payload);
      final body = json.decode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body['success'] == true) {
        return {
          'success': true,
          'data': body['data'] != null ? PetReturnRequest.fromJson(Map<String, dynamic>.from(body['data'])) : null,
          'message': body['message'] ?? 'Response submitted successfully',
        };
      } else {
        return {
          'success': false,
          'message': body['message'] ?? 'Failed to submit response',
        };
      }
    } catch (e) {
      debugPrint('Error submitting donor response: $e');
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }

  /// Confirm physical handover (Adopter or Donor)
  Future<Map<String, dynamic>> confirmHandover(
    int requestId, {
    String? photoUrl,
  }) async {
    try {
      final payload = {
        if (photoUrl != null && photoUrl.trim().isNotEmpty) 'photo_url': photoUrl,
      };

      final res = await _http.postData('api/pet-returns/$requestId/confirm-handover', payload);
      final body = json.decode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body['success'] == true) {
        return {
          'success': true,
          'data': body['data'] != null ? PetReturnRequest.fromJson(Map<String, dynamic>.from(body['data'])) : null,
          'message': body['message'] ?? 'Handover confirmed successfully',
        };
      } else {
        return {
          'success': false,
          'message': body['message'] ?? 'Failed to confirm handover',
        };
      }
    } catch (e) {
      debugPrint('Error confirming handover: $e');
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }

  /// Upload photo via multipart
  Future<String?> uploadPhoto(String filePath) async {
    try {
      final res = await _http.uploadImage('api/pet-returns/upload-photo', {}, filePath);
      final respStr = await res.stream.bytesToString();
      final body = json.decode(respStr);
      if (res.statusCode >= 200 && res.statusCode < 300 && body['success'] == true) {
        return body['data']?['photo_url']?.toString();
      } else {
        debugPrint('Upload photo failed: ${body['message']}');
      }
    } catch (e) {
      debugPrint('Error uploading return photo: $e');
    }
    return null;
  }

  /// Admin: Fetch all return/rehoming requests with filters
  Future<List<PetReturnRequest>> fetchAdminRequests({
    String? requestType,
    String? status,
    String? search,
  }) async {
    try {
      final queryParams = <String, String>{};
      if (requestType != null && requestType.isNotEmpty && requestType != 'All') {
        queryParams['request_type'] = requestType;
      }
      if (status != null && status.isNotEmpty && status != 'All') {
        queryParams['status'] = status;
      }
      if (search != null && search.trim().isNotEmpty) {
        queryParams['search'] = search.trim();
      }

      String endpoint = 'api/pet-returns/admin';
      if (queryParams.isNotEmpty) {
        final qs = Uri(queryParameters: queryParams).query;
        endpoint = '$endpoint?$qs';
      }

      final res = await _http.getData(endpoint);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = json.decode(res.body);
        if (body['success'] == true && body['data'] is List) {
          return (body['data'] as List)
              .map((item) => PetReturnRequest.fromJson(Map<String, dynamic>.from(item)))
              .toList();
        }
      }
    } catch (e) {
      debugPrint('Error fetching admin return requests: $e');
    }
    return [];
  }

  /// Admin: Review request action (approve, reject, request_more_info, offer_public_rehoming)
  Future<Map<String, dynamic>> adminReview(
    int requestId, {
    required String action,
    String? adminNotes,
  }) async {
    try {
      final payload = {
        'action': action,
        if (adminNotes != null && adminNotes.trim().isNotEmpty)
          'admin_notes': adminNotes.trim(),
      };

      final res = await _http.patchData('api/pet-returns/admin/$requestId/review', payload);
      final body = json.decode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body['success'] == true) {
        return {
          'success': true,
          'data': body['data'] != null ? PetReturnRequest.fromJson(Map<String, dynamic>.from(body['data'])) : null,
          'message': body['message'] ?? 'Admin action processed successfully',
        };
      } else {
        return {
          'success': false,
          'message': body['message'] ?? 'Failed to process admin action',
        };
      }
    } catch (e) {
      debugPrint('Error processing admin review: $e');
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }

  /// Admin: Finalize return or rehoming inside MySQL transaction
  Future<Map<String, dynamic>> adminFinalize(
    int requestId, {
    bool adminHandoverConfirmation = true,
    bool? adminPhysicalCustody,
    String? notes,
  }) async {
    try {
      final payload = {
        'admin_handover_confirmation': adminHandoverConfirmation,
        if (adminPhysicalCustody != null) 'admin_physical_custody': adminPhysicalCustody,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      };

      final res = await _http.postData('api/pet-returns/admin/$requestId/finalize', payload);
      final body = json.decode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300 && body['success'] == true) {
        return {
          'success': true,
          'data': body['data'] != null ? PetReturnRequest.fromJson(Map<String, dynamic>.from(body['data'])) : null,
          'message': body['message'] ?? 'Request finalized successfully',
        };
      } else {
        return {
          'success': false,
          'message': body['message'] ?? 'Failed to finalize request',
        };
      }
    } catch (e) {
      debugPrint('Error finalizing request: $e');
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }
}
