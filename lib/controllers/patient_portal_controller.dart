import '../config/api_config.dart';
import '../services/api_service.dart';

class PatientPortalController {
  String get baseUrl => '${ApiEndpoints.baseUrl}/patient-portal';

  Future<Map<String, dynamic>> fetchSummary() async {
    final res = await ApiService.get('$baseUrl/summary');
    final body = ApiService.decodeJsonResponse(
      res,
      fallbackMessage: 'Failed to load patient portal summary',
    );
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? body['error'] ?? 'Failed to load patient summary');
  }

  Future<List<Map<String, dynamic>>> fetchAppointments() async {
    final res = await ApiService.get('$baseUrl/appointments');
    final body = ApiService.decodeJsonResponse(
      res,
      fallbackMessage: 'Failed to load appointments',
    );
    if (res.statusCode == 200 && body['success'] == true) {
      final List raw = body['data'] ?? [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    throw Exception(body['message'] ?? body['error'] ?? 'Failed to load appointments');
  }

  Future<List<Map<String, dynamic>>> fetchPrescriptions() async {
    final res = await ApiService.get('$baseUrl/prescriptions');
    final body = ApiService.decodeJsonResponse(
      res,
      fallbackMessage: 'Failed to load prescriptions',
    );
    if (res.statusCode == 200 && body['success'] == true) {
      final List raw = body['data'] ?? [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    throw Exception(body['message'] ?? body['error'] ?? 'Failed to load prescriptions');
  }

  Future<Map<String, dynamic>> fetchReports() async {
    final res = await ApiService.get('$baseUrl/reports');
    final body = ApiService.decodeJsonResponse(
      res,
      fallbackMessage: 'Failed to load reports',
    );
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? body['error'] ?? 'Failed to load reports');
  }

  Future<List<Map<String, dynamic>>> fetchDoctors() async {
    final res = await ApiService.get('$baseUrl/doctors');
    final body = ApiService.decodeJsonResponse(
      res,
      fallbackMessage: 'Failed to load doctors',
    );
    if (res.statusCode == 200 && body['success'] == true) {
      final List raw = body['data'] ?? [];
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    throw Exception(body['message'] ?? body['error'] ?? 'Failed to load doctors');
  }

  Future<Map<String, dynamic>> fetchDoctorSlots(int doctorId, String date) async {
    final res = await ApiService.get('$baseUrl/doctors/$doctorId/slots?date=$date');
    final body = ApiService.decodeJsonResponse(
      res,
      fallbackMessage: 'Failed to load doctor slots',
    );
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? body['error'] ?? 'Failed to load doctor slots');
  }

  Future<Map<String, dynamic>> requestAppointment({
    required int doctorId,
    required String appointmentDate,
    required String appointmentTime,
    String? reasonForVisit,
  }) async {
    final res = await ApiService.post('$baseUrl/appointments/request', {
      'doctor_id': doctorId,
      'appointment_date': appointmentDate,
      'appointment_time': appointmentTime,
      if (reasonForVisit != null && reasonForVisit.trim().isNotEmpty)
        'reason_for_visit': reasonForVisit.trim(),
    });
    final body = ApiService.decodeJsonResponse(
      res,
      fallbackMessage: 'Failed to submit appointment request',
    );
    if ((res.statusCode == 200 || res.statusCode == 201) && body['success'] == true) {
      return Map<String, dynamic>.from(body['data'] ?? {});
    }
    throw Exception(body['message'] ?? body['error'] ?? 'Failed to submit appointment request');
  }

  Future<Map<String, dynamic>> selectSuggestedSlot({
    required int appointmentId,
    required String date,
    required String time,
  }) async {
    final res = await ApiService.post('$baseUrl/appointments/$appointmentId/select-slot', {
      'date': date,
      'time': time,
    });
    final body = ApiService.decodeJsonResponse(
      res,
      fallbackMessage: 'Failed to confirm selected slot',
    );
    if (res.statusCode == 200 && body['success'] == true) {
      return Map<String, dynamic>.from(body);
    }
    throw Exception(body['message'] ?? body['error'] ?? 'Failed to confirm selected slot');
  }
}
