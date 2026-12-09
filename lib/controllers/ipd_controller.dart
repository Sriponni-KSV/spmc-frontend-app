import 'dart:convert';
import '../services/api_service.dart';
import '../services/bed_sync_service.dart';

import '../config/api_config.dart';

class IpdController {
  String get baseUrl => ApiEndpoints.baseUrl;

  /// Fetch all beds
  Future<List<Map<String, dynamic>>> fetchBeds() async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/beds');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        final parsed = data.map((e) => Map<String, dynamic>.from(e)).toList();
        final int? ver = (body['version'] as num?)?.toInt();
        BedSyncService.instance.updateBeds(parsed, version: ver);
        return parsed;
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch beds');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Add a new bed
  Future<Map<String, dynamic>> createBed({
    required String bedNumber,
    required String wardType,
    String status = 'Available',
  }) async {
    try {
      final response = await ApiService.post(
        '$baseUrl/ipd/beds',
        {
          'bed_number': bedNumber,
          'ward_type': wardType,
          'status': status,
        },
      );
      final body = jsonDecode(response.body);
      if ((response.statusCode == 200 || response.statusCode == 201) && body['success'] == true) {
        BedSyncService.instance.refreshNow();
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to add bed');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Update an existing bed
  Future<Map<String, dynamic>> updateBed({
    required int id,
    required String bedNumber,
    required String wardType,
    required String status,
  }) async {
    try {
      final response = await ApiService.put(
        '$baseUrl/ipd/beds/$id',
        {
          'bed_number': bedNumber,
          'ward_type': wardType,
          'status': status,
        },
      );
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        BedSyncService.instance.refreshNow();
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to update bed');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Quick update bed status (Available, Occupied, Reserved, Cleaning, Maintenance)
  Future<Map<String, dynamic>> updateBedStatus({
    required int id,
    required String status,
  }) async {
    try {
      final response = await ApiService.patch(
        '$baseUrl/ipd/beds/$id/status',
        {'status': status},
      );
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        BedSyncService.instance.refreshNow();
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to update bed status');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Delete a bed
  Future<void> deleteBed(int id) async {
    try {
      final response = await ApiService.delete('$baseUrl/ipd/beds/$id');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        BedSyncService.instance.refreshNow();
        return;
      } else {
        throw Exception(body['message'] ?? 'Failed to delete bed');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch all active nurses (for nurse assignment dropdown)
  Future<List<Map<String, dynamic>>> fetchNurses() async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/nurses');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch nurses');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch all admissions
  Future<List<Map<String, dynamic>>> fetchAdmissions() async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/admissions');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch admissions');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch appointments marked 'Admission Requested' by doctor (awaiting Front Desk processing)
  Future<List<Map<String, dynamic>>> fetchPendingRequests() async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/pending-requests');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch pending requests');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch IPD admission records in 'Pending Allocation' status (awaiting nurse bed assignment)
  Future<List<Map<String, dynamic>>> fetchPendingAdmissions() async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/pending-admissions');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch pending admissions');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Create new admission (assigns bed to patient)
  Future<void> createAdmission(Map<String, dynamic> data) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/admissions', data);
      final body = jsonDecode(response.body);
      if (response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to create admission');
      }
      BedSyncService.instance.refreshNow();
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Doctor recommends patient for IPD admission (no bed allocated yet).
  /// Front Desk will verify and create the admission record.
  Future<void> createPendingAdmission(Map<String, dynamic> data) async {
    try {
      final response = await ApiService.post(
        '$baseUrl/ipd/pending-admission-request',
        data,
      );
      final body = jsonDecode(response.body);
      if (response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to create admission request');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Front Desk creates the admission record after verifying patient, insurance and docs.
  /// Creates a 'Pending Allocation' admission record for the nurse to allocate a bed.
  Future<Map<String, dynamic>> createAdmissionRecord(Map<String, dynamic> data) async {
    try {
      final response = await ApiService.post(
        '$baseUrl/ipd/admissions/admission-counter',
        data,
      );
      final body = jsonDecode(response.body);
      if (response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to create admission record');
      }
      BedSyncService.instance.refreshNow();
      return Map<String, dynamic>.from(body['data'] ?? {});
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Add a doctor progress note to an active admission (reuses daily-updates route).
  Future<void> addDoctorProgressNote(
    int admissionId,
    Map<String, dynamic> noteData,
  ) async {
    try {
      final response = await ApiService.post(
        '$baseUrl/ipd/admissions/$admissionId/daily-updates',
        noteData,
      );
      final body = jsonDecode(response.body);
      if (response.statusCode != 200) {
        throw Exception(body['message'] ?? 'Failed to save progress note');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Add daily nurse notes and vitals update
  Future<void> addDailyUpdate(int admissionId, Map<String, dynamic> updateData) async {
    try {
      final response = await ApiService.post(
        '$baseUrl/ipd/admissions/$admissionId/daily-updates',
        updateData,
      );
      final body = jsonDecode(response.body);
      if (response.statusCode != 200) {
        throw Exception(body['message'] ?? 'Failed to save daily update');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Discharge patient and record summary
  /// For doctor role, pass the structured fields (finalDiagnosis, treatmentSummary, medicationPlan)
  /// and the backend will auto-assemble the discharge_summary.
  Future<void> dischargePatient(
    int admissionId,
    String dischargeSummary, {
    String? finalDiagnosis,
    String? treatmentSummary,
    String? medicationPlan,
    String? dischargeInstructions,
    String? followUpDate,
  }) async {
    try {
      final Map<String, dynamic> body = {};
      if (finalDiagnosis != null && finalDiagnosis.isNotEmpty) {
        body['final_diagnosis'] = finalDiagnosis;
        if (treatmentSummary != null && treatmentSummary.isNotEmpty) {
          body['treatment_summary'] = treatmentSummary;
        }
        if (medicationPlan != null && medicationPlan.isNotEmpty) {
          body['medication_plan'] = medicationPlan;
        }
        if (dischargeInstructions != null && dischargeInstructions.isNotEmpty) {
          body['discharge_instructions'] = dischargeInstructions;
        }
        if (followUpDate != null && followUpDate.isNotEmpty) {
          body['follow_up_date'] = followUpDate;
        }
      } else {
        body['discharge_summary'] = dischargeSummary;
      }
      final response = await ApiService.post(
        '$baseUrl/ipd/admissions/$admissionId/discharge',
        body,
      );
      final respBody = jsonDecode(response.body);
      if (response.statusCode != 200) {
        throw Exception(respBody['message'] ?? 'Failed to discharge patient');
      }
      BedSyncService.instance.refreshNow();
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch prescriptions for an admission
  Future<List<Map<String, dynamic>>> fetchPrescriptions(int admissionId) async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/admissions/$admissionId/prescriptions');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch prescriptions');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Create new prescription
  Future<void> createPrescription(int admissionId, Map<String, dynamic> data) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/admissions/$admissionId/prescriptions', data);
      final body = jsonDecode(response.body);
      if (response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to create prescription');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Stop a prescription
  Future<void> stopPrescription(int prescriptionId) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/prescriptions/$prescriptionId/stop', {});
      final body = jsonDecode(response.body);
      if (response.statusCode != 200) {
        throw Exception(body['message'] ?? 'Failed to stop prescription');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch medication logs for an admission
  Future<List<Map<String, dynamic>>> fetchMedicationLogs(int admissionId) async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/admissions/$admissionId/medication-logs');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch medication logs');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Create medication log
  Future<void> createMedicationLog(int admissionId, Map<String, dynamic> data) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/admissions/$admissionId/medication-logs', data);
      final body = jsonDecode(response.body);
      if (response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to create medication log');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch vitals history for an admission
  Future<List<Map<String, dynamic>>> fetchVitals(int admissionId) async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/admissions/$admissionId/vitals');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch vitals');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Create vitals entry
  Future<void> createVitals(int admissionId, Map<String, dynamic> data) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/admissions/$admissionId/vitals', data);
      final body = jsonDecode(response.body);
      if (response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to create vitals entry');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch ICU alerts for an admission
  Future<List<Map<String, dynamic>>> fetchIcuAlerts(int admissionId) async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/admissions/$admissionId/icu-alerts');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch ICU alerts');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Acknowledge ICU / Critical alert
  Future<Map<String, dynamic>> acknowledgeIcuAlert(int alertId, {String? acknowledgedBy, String? notes}) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/icu-alerts/$alertId/acknowledge', {
        if (acknowledgedBy != null) 'acknowledged_by': acknowledgedBy,
        if (notes != null) 'notes': notes,
      });
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      }
      throw Exception(body['message'] ?? 'Failed to acknowledge alert');
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Resolve ICU / Critical alert
  Future<Map<String, dynamic>> resolveIcuAlert(int alertId, {String? resolvedBy, String? notes}) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/icu-alerts/$alertId/resolve', {
        if (resolvedBy != null) 'resolved_by': resolvedBy,
        if (notes != null) 'notes': notes,
      });
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      }
      throw Exception(body['message'] ?? 'Failed to resolve alert');
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch ICU / Critical alert history (active, acknowledged, resolved)
  Future<List<Map<String, dynamic>>> fetchIcuAlertHistory() async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/icu/alerts/history');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch ICU alert history');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch ICU active alerts across all patients
  Future<List<Map<String, dynamic>>> fetchIcuDashboard() async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/icu/dashboard');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch ICU dashboard');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch progress notes for an admission
  Future<List<Map<String, dynamic>>> fetchProgressNotes(int admissionId) async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/admissions/$admissionId/progress-notes');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch progress notes');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Create progress notes
  Future<void> createProgressNote(int admissionId, Map<String, dynamic> data) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/admissions/$admissionId/progress-notes', data);
      final body = jsonDecode(response.body);
      if (response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to create progress note');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch lab orders for an admission
  Future<List<Map<String, dynamic>>> fetchLabOrders(int admissionId) async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/admissions/$admissionId/lab-orders');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch lab orders');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Create lab order
  Future<void> createLabOrder(int admissionId, Map<String, dynamic> data) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/admissions/$admissionId/lab-orders', data);
      final body = jsonDecode(response.body);
      if (response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to create lab order');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Update lab order status
  Future<void> updateLabOrderStatus(int labOrderId, Map<String, dynamic> data) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/lab-orders/$labOrderId/status', data);
      final body = jsonDecode(response.body);
      if (response.statusCode != 200) {
        throw Exception(body['message'] ?? 'Failed to update lab order status');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch shift handovers for an admission
  Future<List<Map<String, dynamic>>> fetchShiftHandovers(int admissionId) async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/admissions/$admissionId/shift-handovers');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        final List data = body['data'] ?? [];
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch shift handovers');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Create shift handover
  Future<void> createShiftHandover(int admissionId, Map<String, dynamic> data) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/admissions/$admissionId/shift-handovers', data);
      final body = jsonDecode(response.body);
      if (response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to create shift handover');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch fluid balance records and 24h summary
  Future<Map<String, dynamic>> fetchFluidBalance(int admissionId, {String? date}) async {
    try {
      final queryParam = date != null ? '?date=$date' : '';
      final response = await ApiService.get('$baseUrl/ipd/admissions/$admissionId/fluid-balance$queryParam');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch fluid balance records');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Create fluid intake or output entry
  Future<void> createFluidLog(int admissionId, Map<String, dynamic> data) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/admissions/$admissionId/fluid-balance', data);
      final body = jsonDecode(response.body);
      if (response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to record fluid intake/output');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Delete a fluid log entry
  Future<void> deleteFluidLog(int id) async {
    try {
      final response = await ApiService.delete('$baseUrl/ipd/fluid-balance/$id');
      final body = jsonDecode(response.body);
      if (response.statusCode != 200) {
        throw Exception(body['message'] ?? 'Failed to delete fluid record');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Record daily doctor round with structured SOAP notes
  Future<void> createSoapRound(int admissionId, Map<String, dynamic> data) async {
    try {
      final response = await ApiService.post('$baseUrl/ipd/admissions/$admissionId/progress-notes', data);
      final body = jsonDecode(response.body);
      if (response.statusCode != 201) {
        throw Exception(body['message'] ?? 'Failed to record doctor round');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetch aggregated discharge summary data (admission, clinical, investigations, procedures, medications)
  Future<Map<String, dynamic>> fetchDischargeSummaryData(int admissionId) async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/admissions/$admissionId/discharge-summary-data');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      } else {
        throw Exception(body['message'] ?? 'Failed to fetch discharge summary data');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Check whether a patient already has an active IPD admission
  Future<Map<String, dynamic>?> fetchActiveAdmissionForPatient(int patientId) async {
    try {
      final response = await ApiService.get('$baseUrl/ipd/patient/$patientId/active-admission');
      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true && body['has_active_admission'] == true) {
        return Map<String, dynamic>.from(body['data'] ?? {});
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Dismiss duplicate / redundant IPD admission request retaining existing bed
  Future<void> dismissPendingRequest(int appointmentId, {String? reason}) async {
    try {
      final response = await ApiService.post(
        '$baseUrl/ipd/pending-requests/$appointmentId/dismiss',
        {'reason': reason ?? 'Patient already has active IPD admission. Retained existing bed.'},
      );
      final body = jsonDecode(response.body);
      if (response.statusCode != 200 || body['success'] != true) {
        throw Exception(body['message'] ?? 'Failed to dismiss admission request');
      }
    } catch (e) {
      throw Exception(e.toString().replaceAll('Exception: ', ''));
    }
  }
}

