import 'dart:convert';
import 'dart:math';
import '../config/api_config.dart';
import '../services/api_service.dart';

class LoyaltyCoinsController {
  String get _base => '${ApiEndpoints.baseUrl}/loyalty-coins';

  Future<Map<String, dynamic>> fetchWallet(int patientId) async {
    final resp = await ApiService.get('$_base/wallet/$patientId');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to fetch wallet');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<List<Map<String, dynamic>>> fetchPurchases(int patientId) async {
    final resp = await ApiService.get('$_base/purchases/$patientId');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to fetch pharmacy purchases');
    }
    final list = (body['data'] as List?) ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> previewRedemption({
    required int patientId,
    required int coinsToRedeem,
    required double billAmount,
    String? department,
    String? admissionType,
    List<Map<String, dynamic>>? items,
  }) async {
    final resp = await ApiService.post('$_base/redeem/preview', {
      'patient_id': patientId,
      'coins_to_redeem': coinsToRedeem,
      'bill_amount': billAmount,
      if (department != null) 'department': department,
      if (admissionType != null) 'admission_type': admissionType,
      if (items != null) 'items': items,
    });
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to preview redemption');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> fetchHospitalRedemptionInfo(
    int patientId,
  ) async {
    final resp = await ApiService.get(
      '$_base/hospital-redemption/info/$patientId',
    );
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(
        body['message'] ?? 'Failed to fetch hospital redemption info',
      );
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> fetchDepartmentReports() async {
    final resp = await ApiService.get('$_base/reports/departments');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(
        body['message'] ?? 'Failed to fetch department reports',
      );
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> previewMembershipDiscount({
    required int patientId,
    required String department,
    required double subtotal,
    List<Map<String, dynamic>>? items,
  }) async {
    final resp = await ApiService.post('$_base/membership-discount/preview', {
      'patient_id': patientId,
      'department': department,
      'subtotal': subtotal,
      if (items != null) 'items': items,
    });
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(
        body['message'] ?? 'Failed to preview membership discount',
      );
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> fetchMembershipDiscountReport() async {
    final resp = await ApiService.get('$_base/membership-discount/report');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(
        body['message'] ?? 'Failed to fetch membership discount report',
      );
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> fetchSettings() async {
    final resp = await ApiService.get('$_base/settings');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to fetch loyalty settings');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> updateSettings(
    Map<String, dynamic> payload,
  ) async {
    final resp = await ApiService.put('$_base/settings', payload);
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to update loyalty settings');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> fetchAdminDashboard() async {
    final resp = await ApiService.get('$_base/admin-dashboard');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(
        body['message'] ?? 'Failed to fetch loyalty admin dashboard',
      );
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<List<Map<String, dynamic>>> fetchMemberships({
    String search = '',
  }) async {
    final q = search.trim().isNotEmpty
        ? '?search=${Uri.encodeQueryComponent(search.trim())}'
        : '';
    final resp = await ApiService.get('$_base/membership/list$q');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to load memberships');
    }
    final list = (body['data'] as List?) ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> lookupPatientForMembership({
    required String patientMobile,
  }) async {
    final resp = await ApiService.get(
      '$_base/membership/lookup/${Uri.encodeComponent(patientMobile.trim())}',
    );
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(body['message'] ?? 'Patient not found');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> activateMembership({
    required String patientMobile,
    required bool customerOptedIn,
    required bool regularCustomerConfirmed,
    String? performedBy,
  }) async {
    final payload = <String, dynamic>{
      'patient_mobile': patientMobile.trim(),
      'customer_opted_in': customerOptedIn,
      'regular_customer_confirmed': regularCustomerConfirmed,
    };
    if (performedBy != null) {
      payload['performed_by'] = performedBy;
    }
    final resp = await ApiService.post('$_base/membership/activate', payload);
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to activate/renew membership');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> activateMembershipAsPatient({
    required bool customerOptedIn,
  }) async {
    final resp = await ApiService.post('$_base/membership/patient/activate', {
      'customer_opted_in': customerOptedIn,
    });
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to activate membership');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> fetchPatientMembershipSummary(
    int patientId,
  ) async {
    final resp = await ApiService.get('$_base/membership/patient/$patientId');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to fetch membership summary');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  String newConsultationRequestKey() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
  }

  Future<Map<String, dynamic>> fetchConsultationOptions() async {
    final resp = await ApiService.get('$_base/consultation/options');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to load consultation options');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> bookConsultationWithRewards({
    required int doctorId,
    required String appointmentDate,
    required String appointmentTime,
    required String consultationType,
    required String requestKey,
    String? reasonForVisit,
  }) async {
    final resp = await ApiService.post('$_base/consultation/book', {
      'doctor_id': doctorId,
      'appointment_date': appointmentDate,
      'appointment_time': appointmentTime,
      'consultation_type': consultationType,
      'request_key': requestKey,
      if (reasonForVisit != null && reasonForVisit.trim().isNotEmpty)
        'reason_for_visit': reasonForVisit.trim(),
    });
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to book reward consultation');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<List<Map<String, dynamic>>> fetchConsultationRedemptions() async {
    final resp = await ApiService.get('$_base/consultation/redemptions');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 ||
        resp.statusCode >= 300 ||
        body['success'] != true) {
      throw Exception(
        body['message'] ?? 'Failed to fetch consultation redemptions',
      );
    }
    final list = (body['data'] as List?) ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
