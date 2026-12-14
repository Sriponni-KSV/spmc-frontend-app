import 'dart:convert';
import '../config/api_config.dart';
import '../services/api_service.dart';

class PharmacyLoyaltyController {
  String get _base => '${ApiEndpoints.baseUrl}/pharmacy/loyalty';

  Future<Map<String, dynamic>> _getJson(String url) async {
    final resp = await ApiService.get(url);
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Request failed');
    }
    return Map<String, dynamic>.from(body);
  }

  Future<Map<String, dynamic>> _postJson(String url, Map<String, dynamic> payload) async {
    final resp = await ApiService.post(url, payload);
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Request failed');
    }
    return Map<String, dynamic>.from(body);
  }

  Future<Map<String, dynamic>> fetchDashboard() async {
    final body = await _getJson('$_base/dashboard');
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<List<Map<String, dynamic>>> fetchMembers({
    String search = '',
    String tier = 'All',
    String status = 'All',
  }) async {
    final params = <String>[];
    if (search.trim().isNotEmpty) params.add('search=${Uri.encodeQueryComponent(search.trim())}');
    if (tier != 'All') params.add('tier=${Uri.encodeQueryComponent(tier)}');
    if (status != 'All') params.add('status=${Uri.encodeQueryComponent(status)}');
    final qs = params.isEmpty ? '' : '?${params.join('&')}';
    final body = await _getJson('$_base/members$qs');
    return List<Map<String, dynamic>>.from(body['data'] ?? []);
  }

  Future<Map<String, dynamic>?> fetchMemberProfileByMobile(String mobile) async {
    final clean = mobile.replaceAll(RegExp(r'\D'), '');
    if (clean.isEmpty) return null;
    final resp = await ApiService.get('$_base/members/by-mobile/$clean');
    if (resp.statusCode == 404) return null;
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to fetch member');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> registerMember(Map<String, dynamic> payload) async {
    final body = await _postJson('$_base/members', payload);
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> updateMember(int id, Map<String, dynamic> payload) async {
    final resp = await ApiService.put('$_base/members/$id', payload);
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to update member');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> adjustPoints(
    int memberId, {
    required int pointsDelta,
    required String reason,
    String? performedBy,
    String? performedRole,
  }) async {
    final body = await _postJson('$_base/members/$memberId/adjust-points', {
      'points_delta': pointsDelta,
      'reason': reason,
      if (performedBy != null) 'performed_by': performedBy,
      if (performedRole != null) 'performed_role': performedRole,
    });
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> calculatePreview({
    String? mobileNumber,
    int? memberId,
    required List<Map<String, dynamic>> items,
    double discount = 0,
    int redeemPoints = 0,
    int? offerId,
  }) async {
    final body = await _postJson('$_base/calculate-preview', {
      if (mobileNumber != null && mobileNumber.isNotEmpty) 'mobile_number': mobileNumber,
      if (memberId != null) 'member_id': memberId,
      'items': items,
      'discount': discount,
      'redeem_points': redeemPoints,
      if (offerId != null) 'offer_id': offerId,
    });
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<List<Map<String, dynamic>>> fetchOffers() async {
    final body = await _getJson('$_base/offers');
    return List<Map<String, dynamic>>.from(body['data'] ?? []);
  }

  Future<Map<String, dynamic>> createOffer(Map<String, dynamic> payload) async {
    final body = await _postJson('$_base/offers', payload);
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<void> toggleOffer(int id) async {
    final resp = await ApiService.patch('$_base/offers/$id/toggle', {});
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to toggle offer');
    }
  }

  Future<void> deleteOffer(int id) async {
    final resp = await ApiService.delete('$_base/offers/$id');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to delete offer');
    }
  }

  Future<Map<String, dynamic>> fetchSettings() async {
    final body = await _getJson('$_base/settings');
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> updateSettings(Map<String, dynamic> payload) async {
    final resp = await ApiService.put('$_base/settings', payload);
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to save settings');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> fetchReports() async {
    final body = await _getJson('$_base/reports');
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<List<Map<String, dynamic>>> fetchNotifications() async {
    final body = await _getJson('$_base/notifications');
    return List<Map<String, dynamic>>.from(body['data'] ?? []);
  }

  Future<String> sendCampaignNotifications(Map<String, dynamic> payload) async {
    final body = await _postJson('$_base/notifications/send', payload);
    return body['message']?.toString() ?? 'Notifications dispatched';
  }

  Future<List<Map<String, dynamic>>> fetchAuditLogs() async {
    final body = await _getJson('$_base/audit-logs');
    return List<Map<String, dynamic>>.from(body['data'] ?? []);
  }

  Future<Map<String, dynamic>> fetchBackupExport() async {
    return _getJson('$_base/backup-export');
  }

  // Benefits & Vouchers
  Future<List<Map<String, dynamic>>> fetchBenefits() async {
    final body = await _getJson('$_base/benefits');
    return List<Map<String, dynamic>>.from(body['data'] ?? []);
  }

  Future<Map<String, dynamic>> createBenefit(Map<String, dynamic> payload) async {
    final body = await _postJson('$_base/benefits', payload);
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<void> toggleBenefit(int id) async {
    final resp = await ApiService.patch('$_base/benefits/$id/toggle', {});
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to toggle benefit');
    }
  }

  Future<List<Map<String, dynamic>>> fetchVouchers({int? memberId, String status = 'All'}) async {
    final params = <String>[];
    if (memberId != null) params.add('member_id=$memberId');
    if (status != 'All') params.add('status=${Uri.encodeQueryComponent(status)}');
    final qs = params.isEmpty ? '' : '?${params.join('&')}';
    final body = await _getJson('$_base/vouchers$qs');
    return List<Map<String, dynamic>>.from(body['data'] ?? []);
  }

  Future<Map<String, dynamic>> redeemBenefitVoucher({
    required int memberId,
    required int benefitId,
    String? notes,
    String? issuedBy,
  }) async {
    final body = await _postJson('$_base/vouchers/redeem', {
      'member_id': memberId,
      'benefit_id': benefitId,
      if (notes != null) 'notes': notes,
      if (issuedBy != null) 'issued_by': issuedBy,
    });
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<Map<String, dynamic>> updateVoucherStatus(
    int voucherId, {
    required String status,
    int? usedInvoiceId,
    String? performedBy,
  }) async {
    final resp = await ApiService.patch('$_base/vouchers/$voucherId/status', {
      'status': status,
      if (usedInvoiceId != null) 'used_invoice_id': usedInvoiceId,
      if (performedBy != null) 'performed_by': performedBy,
    });
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to update voucher status');
    }
    return Map<String, dynamic>.from(body['data'] ?? {});
  }

  Future<List<Map<String, dynamic>>> fetchPrescriptionPurchases({
    String search = '',
  }) async {
    final encoded = Uri.encodeQueryComponent(search.trim());
    final query = search.trim().isNotEmpty ? '?search=$encoded' : '';
    final resp = await ApiService.get('$_base/prescription-purchases$query');
    final body = jsonDecode(resp.body);
    if (resp.statusCode < 200 || resp.statusCode >= 300 || body['success'] != true) {
      throw Exception(body['message'] ?? 'Failed to load prescription purchases');
    }
    final list = (body['data'] as List?) ?? [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
