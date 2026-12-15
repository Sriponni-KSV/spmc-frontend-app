import 'dart:convert';
import '../config/api_config.dart';
import '../services/api_service.dart';

class PatientRewardsController {
  String get _base => '${ApiEndpoints.baseUrl}/patient-rewards';

  Future<Map<String, dynamic>> fetchDashboard() async {
    final resp = await ApiService.get('$_base/dashboard');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to fetch patient rewards dashboard');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> fetchPatientAccount(String patientKey) async {
    final resp = await ApiService.get('$_base/accounts/${Uri.encodeComponent(patientKey.trim())}');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Patient reward account not found');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> redeemCashback({
    required int patientId,
    required double cashbackAmount,
    String? reason,
    String? performedBy,
  }) async {
    final resp = await ApiService.post('$_base/redeem', {
      'patient_id': patientId,
      'cashback_amount': cashbackAmount,
      if (reason != null) 'reason': reason,
      if (performedBy != null) 'performed_by': performedBy,
    });
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to redeem cashback');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> fetchSettings() async {
    final resp = await ApiService.get('$_base/settings');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to fetch settings');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> updateSettings(Map<String, dynamic> payload) async {
    final resp = await ApiService.put('$_base/settings', payload);
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to update settings');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<List<Map<String, dynamic>>> fetchAuditLogs() async {
    final resp = await ApiService.get('$_base/audit-logs');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to fetch audit logs');
    }
    return List<Map<String, dynamic>>.from(body['data'] ?? []);
  }
}

