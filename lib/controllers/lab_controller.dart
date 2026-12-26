import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../services/api_service.dart';

import '../config/api_config.dart';

class LabController {
  String get baseUrl => ApiEndpoints.baseUrl;

  /// Fetch all lab requests, with optional filters
  Future<List<Map<String, dynamic>>> fetchLabRequests({String? status, int? patientId}) async {
    try {
      String url = '$baseUrl/lab/requests';
      final List<String> queryParams = [];
      if (status != null && status.isNotEmpty) {
        queryParams.add('status=${Uri.encodeComponent(status)}');
      }
      if (patientId != null) {
        queryParams.add('patient_id=$patientId');
      }
      if (queryParams.isNotEmpty) {
        url += '?${queryParams.join('&')}';
      }

      final response = await ApiService.get(url);
      final body = ApiService.decodeJsonResponse(response);

      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return List<Map<String, dynamic>>.from(data);
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch lab requests');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch dashboard stats for lab technician
  Future<Map<String, dynamic>> fetchLabStats() async {
    try {
      final url = '$baseUrl/lab/stats';
      final response = await ApiService.get(url);
      final body = ApiService.decodeJsonResponse(response);

      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch lab stats');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Update lab request (e.g. status update, result submission)
  Future<Map<String, dynamic>> updateLabRequest({
    required int id,
    required String status,
    List<Map<String, dynamic>>? resultDetails,
    String? remarks,
    String? attachmentUrl,
    int? processedBy,
    int? targetTatMinutes,
    String? priority,
    int? processingDurationMinutes,
    String? delayReason,
    String? scheduledStartOverride,
    int? verifiedBy,
    String? verifiedByName,
  }) async {
    try {
      final url = '$baseUrl/lab/requests/$id';
      final Map<String, dynamic> data = {
        'status': status,
        'result_details': resultDetails,
        'remarks': remarks,
        'attachment_url': attachmentUrl,
        'processed_by': processedBy,
        if (targetTatMinutes != null) 'target_tat_minutes': targetTatMinutes,
        if (priority != null) 'priority': priority,
        if (processingDurationMinutes != null) 'processing_duration_minutes': processingDurationMinutes,
        if (delayReason != null) 'delay_reason': delayReason,
        if (scheduledStartOverride != null) 'scheduled_start_override': scheduledStartOverride,
        if (verifiedBy != null) 'verified_by': verifiedBy,
        if (verifiedByName != null && verifiedByName.trim().isNotEmpty)
          'verified_by_name': verifiedByName.trim(),
      };

      final response = await ApiService.put(url, data);
      final body = ApiService.decodeJsonResponse(response);

      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to update lab request');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Verify and publish a lab report (Step 6: Report Verification)
  Future<Map<String, dynamic>> verifyLabRequest({
    required int id,
    int? verifiedBy,
    String? verifiedByName,
    String? remarks,
  }) async {
    try {
      final url = '$baseUrl/lab/requests/$id/verify';
      final response = await ApiService.post(url, {
        if (verifiedBy != null) 'verified_by': verifiedBy,
        if (verifiedByName != null && verifiedByName.trim().isNotEmpty)
          'verified_by_name': verifiedByName.trim(),
        if (remarks != null && remarks.trim().isNotEmpty) 'remarks': remarks.trim(),
      });
      final body = ApiService.decodeJsonResponse(response);
      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      }
      throw Exception(body['message'] ?? 'Failed to verify lab report');
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Generate a live PDF preview from the entered test values before submission
  Future<List<int>> previewLabReportPdf({
    required int id,
    required List<Map<String, dynamic>> resultDetails,
    String? remarks,
    String? processedByName,
  }) async {
    try {
      final url = '$baseUrl/lab/requests/$id/pdf-preview';
      final response = await ApiService.post(url, {
        'result_details': resultDetails,
        'remarks': remarks ?? '',
        if (processedByName != null && processedByName.trim().isNotEmpty)
          'processed_by_name': processedByName.trim(),
      });
      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        return response.bodyBytes;
      }
      final body = ApiService.decodeJsonResponse(response);
      throw Exception(body['message'] ?? 'Failed to generate PDF preview');
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch lab config
  Future<Map<String, dynamic>> fetchLabConfig() async {
    try {
      final url = '$baseUrl/lab/config';
      final response = await ApiService.get(url);
      final body = ApiService.decodeJsonResponse(response);

      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch lab config');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Update lab config
  Future<Map<String, dynamic>> updateLabConfig({
    required String openingTime,
    required String closingTime,
    required List<int> weeklyOffs,
    required List<String> holidays,
  }) async {
    try {
      final url = '$baseUrl/lab/config';
      final Map<String, dynamic> data = {
        'opening_time': openingTime,
        'closing_time': closingTime,
        'weekly_offs': weeklyOffs,
        'holidays': holidays,
      };

      final response = await ApiService.put(url, data);
      final body = ApiService.decodeJsonResponse(response);

      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to update lab config');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch test master items
  Future<List<Map<String, dynamic>>> fetchTestMaster() async {
    try {
      final url = '$baseUrl/lab/test-master';
      final response = await ApiService.get(url);
      final body = ApiService.decodeJsonResponse(response);

      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return List<Map<String, dynamic>>.from(data);
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch test master');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Update test master item
  Future<Map<String, dynamic>> updateTestMaster({
    required int id,
    String? testName,
    int? processingDurationMinutes,
  }) async {
    try {
      final url = '$baseUrl/lab/test-master/$id';
      final Map<String, dynamic> data = {
        if (testName != null) 'test_name': testName,
        if (processingDurationMinutes != null) 'processing_duration_minutes': processingDurationMinutes,
      };

      final response = await ApiService.put(url, data);
      final body = ApiService.decodeJsonResponse(response);

      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to update test master');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch all lab technicians
  Future<List<Map<String, dynamic>>> fetchTechnicians() async {
    try {
      final url = '$baseUrl/lab/resources/technicians';
      final response = await ApiService.get(url);
      final body = ApiService.decodeJsonResponse(response);

      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return List<Map<String, dynamic>>.from(data);
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch technicians');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Update lab technician status
  Future<Map<String, dynamic>> updateTechnicianStatus({
    required int id,
    required String status,
  }) async {
    try {
      final url = '$baseUrl/lab/resources/technicians/$id';
      final Map<String, dynamic> data = {
        'status': status,
      };

      final response = await ApiService.put(url, data);
      final body = ApiService.decodeJsonResponse(response);

      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to update technician status');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch all lab machines
  Future<List<Map<String, dynamic>>> fetchMachines() async {
    try {
      final url = '$baseUrl/lab/resources/machines';
      final response = await ApiService.get(url);
      final body = ApiService.decodeJsonResponse(response);

      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return List<Map<String, dynamic>>.from(data);
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch machines');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Update lab machine status
  Future<Map<String, dynamic>> updateMachineStatus({
    required int id,
    required String status,
  }) async {
    try {
      final url = '$baseUrl/lab/resources/machines/$id';
      final Map<String, dynamic> data = {
        'status': status,
      };

      final response = await ApiService.put(url, data);
      final body = ApiService.decodeJsonResponse(response);

      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to update machine status');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch all laboratory samples with barcode & tracking status
  Future<List<Map<String, dynamic>>> fetchLabSamples({
    String? sampleStatus,
    String? source,
    String? search,
  }) async {
    try {
      String url = '$baseUrl/lab/samples';
      final List<String> params = [];
      if (sampleStatus != null && sampleStatus.isNotEmpty && sampleStatus != 'All') {
        params.add('sample_status=${Uri.encodeComponent(sampleStatus)}');
      }
      if (source != null && source.isNotEmpty && source != 'All') {
        params.add('source=${Uri.encodeComponent(source)}');
      }
      if (search != null && search.trim().isNotEmpty) {
        params.add('search=${Uri.encodeComponent(search.trim())}');
      }
      if (params.isNotEmpty) {
        url += '?${params.join('&')}';
      }

      final response = await ApiService.get(url);
      final body = ApiService.decodeJsonResponse(response);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return List<Map<String, dynamic>>.from(
          data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
        );
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch lab samples');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Lookup a sample by scanned/entered barcode or request ID
  Future<Map<String, dynamic>> lookupSampleByBarcode(String barcode) async {
    try {
      final url = '$baseUrl/lab/samples/lookup/${Uri.encodeComponent(barcode.trim())}';
      final response = await ApiService.get(url);
      final body = ApiService.decodeJsonResponse(response);
      if (response.statusCode == 200 && body['success'] == true && body['data'] is Map) {
        return Map<String, dynamic>.from(body['data']);
      } else {
        throw Exception(body['message'] ?? 'Sample not found');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Generate or regenerate a barcode for a single lab request
  Future<Map<String, dynamic>> generateSampleBarcode({
    required int requestId,
    bool regenerate = false,
    String? sampleType,
    String? containerType,
    String? sampleLocation,
    String? actorName,
    String? notes,
  }) async {
    try {
      final url = '$baseUrl/lab/requests/$requestId/sample/barcode';
      final response = await ApiService.post(url, {
        'regenerate': regenerate,
        if (sampleType != null && sampleType.trim().isNotEmpty) 'sample_type': sampleType.trim(),
        if (containerType != null && containerType.trim().isNotEmpty) 'container_type': containerType.trim(),
        if (sampleLocation != null && sampleLocation.trim().isNotEmpty) 'sample_location': sampleLocation.trim(),
        if (actorName != null && actorName.trim().isNotEmpty) 'actor_name': actorName.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      });
      final body = ApiService.decodeJsonResponse(response);
      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to generate barcode');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Bulk generate barcodes for requests without barcodes
  Future<Map<String, dynamic>> generateBulkBarcodes({
    List<int>? requestIds,
    String? actorName,
  }) async {
    try {
      final url = '$baseUrl/lab/samples/generate-bulk';
      final response = await ApiService.post(url, {
        if (requestIds != null && requestIds.isNotEmpty) 'request_ids': requestIds,
        if (actorName != null && actorName.trim().isNotEmpty) 'actor_name': actorName.trim(),
      });
      final body = ApiService.decodeJsonResponse(response);
      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body);
      } else {
        throw Exception(body['message'] ?? 'Failed to bulk generate barcodes');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Update sample custody status, location, and tracking timeline
  Future<Map<String, dynamic>> updateSampleTracking({
    required int requestId,
    required String sampleStatus,
    String? sampleType,
    String? containerType,
    String? sampleLocation,
    String? collectedBy,
    String? actorName,
    String? notes,
  }) async {
    try {
      final url = '$baseUrl/lab/requests/$requestId/sample/track';
      final response = await ApiService.put(url, {
        'sample_status': sampleStatus,
        if (sampleType != null && sampleType.trim().isNotEmpty) 'sample_type': sampleType.trim(),
        if (containerType != null && containerType.trim().isNotEmpty) 'container_type': containerType.trim(),
        if (sampleLocation != null && sampleLocation.trim().isNotEmpty) 'sample_location': sampleLocation.trim(),
        if (collectedBy != null && collectedBy.trim().isNotEmpty) 'collected_by': collectedBy.trim(),
        if (actorName != null && actorName.trim().isNotEmpty) 'actor_name': actorName.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      });
      final body = ApiService.decodeJsonResponse(response);
      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to update sample tracking');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }
}
