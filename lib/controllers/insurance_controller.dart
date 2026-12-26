import '../config/api_config.dart';
import '../services/api_service.dart';

class InsuranceController {
  String get baseUrl => ApiEndpoints.baseUrl;

  Future<Map<String, dynamic>> searchPatientsForClaim(String query) async {
    final url = '$baseUrl/insurance/patients/search?q=${Uri.encodeComponent(query)}';
    final res = await ApiService.get(url);
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return {
        'patients': List<Map<String, dynamic>>.from(body['data'] ?? []),
        'doctors': List<Map<String, dynamic>>.from(body['doctors'] ?? []),
      };
    }
    throw Exception(body['message'] ?? 'Failed to search patients');
  }

  Future<List<Map<String, dynamic>>> fetchPayers() async {
    final res = await ApiService.get('$baseUrl/insurance/payers');
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return List<Map<String, dynamic>>.from(body['data'] ?? []);
    }
    throw Exception(body['message'] ?? 'Failed to load payers');
  }

  Future<Map<String, dynamic>> createPayer(Map<String, dynamic> payload) async {
    final res = await ApiService.post('$baseUrl/insurance/payers', payload);
    final body = ApiService.decodeJsonResponse(res);
    if ((res.statusCode == 200 || res.statusCode == 201) && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to create payer');
  }

  Future<Map<String, dynamic>> fetchPayerDetails(int payerId) async {
    final res = await ApiService.get('$baseUrl/insurance/payers/$payerId/details');
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to load payer setup details');
  }

  Future<void> addTariff(int payerId, Map<String, dynamic> payload) async {
    final res = await ApiService.post('$baseUrl/insurance/payers/$payerId/tariffs', payload);
    final body = ApiService.decodeJsonResponse(res);
    if ((res.statusCode != 200 && res.statusCode != 201) || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to save tariff');
    }
  }

  Future<void> addChecklistItem(int payerId, Map<String, dynamic> payload) async {
    final res = await ApiService.post('$baseUrl/insurance/payers/$payerId/checklists', payload);
    final body = ApiService.decodeJsonResponse(res);
    if ((res.statusCode != 200 && res.statusCode != 201) || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to save checklist item');
    }
  }

  Future<void> savePayerRules(int payerId, Map<String, dynamic> payload) async {
    final res = await ApiService.put('$baseUrl/insurance/payers/$payerId/rules', payload);
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode != 200 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to save payer rules');
    }
  }

  Future<List<Map<String, dynamic>>> fetchMyTasks() async {
    final res = await ApiService.get('$baseUrl/insurance/my-tasks');
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return List<Map<String, dynamic>>.from(body['data'] ?? []);
    }
    throw Exception(body['message'] ?? 'Failed to load pending tasks');
  }

  Future<List<Map<String, dynamic>>> fetchClaims({String q = '', String status = 'All'}) async {
    final url = '$baseUrl/insurance/claims?q=${Uri.encodeComponent(q)}&status=${Uri.encodeComponent(status)}';
    final res = await ApiService.get(url);
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return List<Map<String, dynamic>>.from(body['data'] ?? []);
    }
    throw Exception(body['message'] ?? 'Failed to load claims');
  }

  Future<Map<String, dynamic>> fetchClaimDetail(int claimId) async {
    final res = await ApiService.get('$baseUrl/insurance/claims/$claimId');
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to load claim detail');
  }

  Future<Map<String, dynamic>> createClaim(Map<String, dynamic> payload) async {
    final res = await ApiService.post('$baseUrl/insurance/claims', payload);
    final body = ApiService.decodeJsonResponse(res);
    if ((res.statusCode == 200 || res.statusCode == 201) && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to register claim');
  }

  Future<Map<String, dynamic>> verifyEligibility(int claimId, Map<String, dynamic> payload) async {
    final res = await ApiService.post('$baseUrl/insurance/claims/$claimId/eligibility', payload);
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to verify eligibility');
  }

  Future<Map<String, dynamic>> saveClinicalDetails(int claimId, Map<String, dynamic> payload) async {
    final res = await ApiService.post('$baseUrl/insurance/claims/$claimId/clinical', payload);
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to save clinical details');
  }

  Future<Map<String, dynamic>> uploadDocument(int claimId, Map<String, dynamic> payload) async {
    final res = await ApiService.post('$baseUrl/insurance/claims/$claimId/documents', payload);
    final body = ApiService.decodeJsonResponse(res);
    if ((res.statusCode == 200 || res.statusCode == 201) && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to attach document');
  }

  Future<Map<String, dynamic>> sendPreAuth(int claimId, {required double estimatedAmount}) async {
    final res = await ApiService.post('$baseUrl/insurance/claims/$claimId/preauth', {
      'estimated_amount': estimatedAmount,
    });
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to send pre-auth');
  }

  Future<Map<String, dynamic>> recordPayerResponse(int claimId, Map<String, dynamic> payload) async {
    final res = await ApiService.post('$baseUrl/insurance/claims/$claimId/response', payload);
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to record payer response');
  }

  Future<Map<String, dynamic>> replyToQuery(
    int claimId,
    int queryId, {
    String? replyText,
    bool sendToPayer = false,
  }) async {
    final res = await ApiService.post('$baseUrl/insurance/claims/$claimId/queries/$queryId/reply', {
      if (replyText != null) 'reply_text': replyText,
      'send_to_payer': sendToPayer,
    });
    final body = ApiService.decodeJsonResponse(res);
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? 'Failed to reply to query');
  }
}
