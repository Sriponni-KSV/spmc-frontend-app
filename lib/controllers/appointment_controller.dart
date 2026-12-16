import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/appointment_model.dart';
import '../services/api_service.dart';

import '../config/api_config.dart';

class AppointmentController {
  String get baseUrl => ApiEndpoints.baseUrl;

  Future<List<AppointmentModel>> fetchAppointments() async {
    try {
      final response = await ApiService.get('$baseUrl/appointments');
      final body = jsonDecode(response.body);

      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => AppointmentModel.fromJson(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch appointments');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<AppointmentModel> bookAppointment(AppointmentModel appointment) async {
    try {
      final response = await ApiService.post(
        '$baseUrl/appointments',
        appointment.toJson(),
      );
      final body = jsonDecode(response.body);

      if (response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to book appointment');
      }

      return AppointmentModel.fromJson(body['data']);
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<Map<String, dynamic>> previewConsultationFee({
    required int patientId,
    int? doctorId,
    String? doctorName,
    String? appointmentDate,
    String? appointmentType,
  }) async {
    try {
      final queryParams = <String, String>{
        'patient_id': patientId.toString(),
        if (doctorId != null) 'doctor_id': doctorId.toString(),
        if (doctorName != null) 'doctor_name': doctorName,
        if (appointmentDate != null) 'appointment_date': appointmentDate,
        if (appointmentType != null) 'appointment_type': appointmentType,
      };
      final uri = Uri.parse('$baseUrl/appointments/fee-preview').replace(queryParameters: queryParams);
      final response = await ApiService.get(uri.toString());
      final body = jsonDecode(response.body);

      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data']);
      } else {
        throw Exception(body['message'] ?? 'Failed to preview consultation fee');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<void> updateStatus(
    int id,
    String status, {
    String? cancellationReason,
  }) async {
    try {
      final body = <String, dynamic>{'status': status};
      if (cancellationReason != null) {
        body['cancellation_reason'] = cancellationReason;
      }
      final response = await ApiService.patch(
        '$baseUrl/appointments/$id/status',
        body,
      );
      final responseBody = jsonDecode(response.body);

      if (response.statusCode != 200) {
        throw Exception(responseBody['message'] ?? 'Failed to update status');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<AppointmentModel> startSecondConsultation(AppointmentModel appt) async {
    try {
      final response = await ApiService.post(
        '$baseUrl/appointments/${appt.id ?? 0}/second-consultation',
        {
          'patient_id': appt.patientId,
          'patient_name': appt.patientName,
          'doctor_name': appt.doctorName,
          'department': appt.department,
        },
      );
      final responseBody = jsonDecode(response.body);
      if (response.statusCode != 201 && response.statusCode != 200) {
        throw Exception(
          responseBody['message'] ?? 'Failed to start second consultation',
        );
      }
      return AppointmentModel.fromJson(
        Map<String, dynamic>.from(responseBody['data']),
      );
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<void> updateVitals(int id, Map<String, dynamic> vitalsData) async {
    try {
      final response = await ApiService.patch(
        '$baseUrl/appointments/$id/vitals',
        vitalsData,
      );
      final responseBody = jsonDecode(response.body);

      if (response.statusCode != 200) {
        throw Exception(responseBody['message'] ?? 'Failed to update vitals');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<void> saveConsultation(Map<String, dynamic> consultationData) async {
    try {
      final response = await ApiService.post(
        '$baseUrl/appointments/consultation',
        consultationData,
      );
      final body = jsonDecode(response.body);

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to save consultation');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<void> updateConsultation(
    int consultationId,
    Map<String, dynamic> consultationData,
  ) async {
    try {
      final response = await ApiService.put(
        '$baseUrl/appointments/consultation/$consultationId',
        consultationData,
      );
      final body = jsonDecode(response.body);

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to update consultation');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<List<Map<String, dynamic>>> fetchConsultationsByPatient(
    int patientId,
  ) async {
    try {
      final response = await ApiService.get(
        '$baseUrl/appointments/consultation/patient/$patientId',
      );
      final body = jsonDecode(response.body);

      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data
            .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
            .toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch consultations');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<List<Map<String, dynamic>>> fetchConsultationsByDoctor(
    String doctorName,
  ) async {
    try {
      final encodedName = Uri.encodeComponent(doctorName);
      final response = await ApiService.get(
        '$baseUrl/appointments/consultation/doctor/$encodedName',
      );
      final body = jsonDecode(response.body);

      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data
            .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
            .toList();
      } else {
        throw Exception(
          body['message'] ?? 'Failed to fetch doctor consultations',
        );
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<List<Map<String, dynamic>>> fetchConsultations() async {
    try {
      final response = await ApiService.get(
        '$baseUrl/appointments/consultations',
      );
      final body = jsonDecode(response.body);

      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data
            .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
            .toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch consultations');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  // ─── Admin-only Methods ───────────────────────────────────────────────────

  /// Fetch appointments with optional filters (Admin/Super Admin only)
  Future<List<AppointmentModel>> fetchAdminAppointments({
    String? date,
    String? doctor,
    String? status,
    String? department,
  }) async {
    try {
      final params = <String, String>{};
      if (date != null && date.isNotEmpty) params['date'] = date;
      if (doctor != null && doctor.isNotEmpty) params['doctor'] = doctor;
      if (status != null && status != 'All') params['status'] = status;
      if (department != null && department != 'All')
        params['department'] = department;

      final uri = Uri.parse(
        '$baseUrl/admin-appointments',
      ).replace(queryParameters: params.isEmpty ? null : params);

      final response = await ApiService.get(uri.toString());
      final body = jsonDecode(response.body);

      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => AppointmentModel.fromJson(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch appointments');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Admin override: update status, reassign doctor, reschedule
  /// [overrideReason] is mandatory
  Future<void> adminOverrideAppointment({
    required int id,
    String? status,
    String? doctorName,
    String? appointmentDate,
    String? appointmentTime,
    String? patientName,
    String? department,
    String? appointmentType,
    int? bloodPressureSystolic,
    int? bloodPressureDiastolic,
    double? sugarLevel,
    double? temperature,
    String? reasonForVisit,
    required String overrideReason,
  }) async {
    try {
      final body = <String, dynamic>{'override_reason': overrideReason};
      if (status != null) body['status'] = status;
      if (doctorName != null) body['doctor_name'] = doctorName;
      if (appointmentDate != null) body['appointment_date'] = appointmentDate;
      if (appointmentTime != null) body['appointment_time'] = appointmentTime;
      if (patientName != null) body['patient_name'] = patientName;
      if (department != null) body['department'] = department;
      if (appointmentType != null) body['appointment_type'] = appointmentType;
      if (bloodPressureSystolic != null)
        body['blood_pressure_systolic'] = bloodPressureSystolic;
      if (bloodPressureDiastolic != null)
        body['blood_pressure_diastolic'] = bloodPressureDiastolic;
      if (sugarLevel != null) body['sugar_level'] = sugarLevel;
      if (temperature != null) body['temperature'] = temperature;
      if (reasonForVisit != null) body['reason_for_visit'] = reasonForVisit;

      final response = await ApiService.patch(
        '$baseUrl/admin-appointments/$id/override',
        body,
      );
      final responseBody = jsonDecode(response.body);

      if (response.statusCode != 200) {
        throw Exception(
          responseBody['message'] ?? 'Failed to apply admin override',
        );
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch a single appointment by ID with audit fields (Admin/Super Admin only)
  Future<AppointmentModel> fetchAdminAppointmentById(int id) async {
    try {
      final response = await ApiService.get('$baseUrl/admin-appointments/$id');
      final body = jsonDecode(response.body);

      if (response.statusCode == 200 && body['success'] == true) {
        return AppointmentModel.fromJson(body['data']);
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch appointment');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<Map<String, dynamic>> checkDoctorAvailability({
    int? doctorId,
    String? doctorName,
    required String date,
    String? time,
    int? excludeAppointmentId,
  }) async {
    try {
      final queryParams = <String, String>{
        'date': date,
        if (doctorId != null) 'doctor_id': doctorId.toString(),
        if (doctorName != null && doctorName.isNotEmpty) 'doctor_name': doctorName,
        if (time != null && time.isNotEmpty) 'time': time,
        if (excludeAppointmentId != null)
          'exclude_appointment_id': excludeAppointmentId.toString(),
      };
      final uri = Uri.parse('$baseUrl/appointments/doctor-availability')
          .replace(queryParameters: queryParams);
      final response = await ApiService.get(uri.toString());
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      }
      throw Exception(body['message'] ?? 'Failed to check doctor availability');
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<Map<String, dynamic>> nurseReviewAppointment({
    required int appointmentId,
    required String action,
    List<Map<String, String>>? suggestedSlots,
    String? reason,
  }) async {
    try {
      final response = await ApiService.patch(
        '$baseUrl/appointments/$appointmentId/nurse-review',
        {
          'action': action,
          if (suggestedSlots != null) 'suggested_slots': suggestedSlots,
          if (reason != null) 'reason': reason,
        },
      );
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body);
      }
      throw Exception(body['message'] ?? 'Failed to review appointment');
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }
}
