import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../core/routes/route_constants.dart';
import '../utils/logout_helper.dart';
import '../utils/app_theme.dart';
import '../controllers/ipd_controller.dart';
import '../controllers/ot_controller.dart';
import '../controllers/nurse_shift_controller.dart';
import '../controllers/patient_controller.dart';
import '../providers/auth_provider.dart';
import '../widgets/nurse_widgets.dart' hide PatientModel;
import '../widgets/custom_dropdown_search.dart';
import '../services/api_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../config/api_config.dart';
import '../utils/app_localizations.dart';
import '../utils/vitals_validator.dart';
import '../widgets/app_top_bar_actions.dart';
import '../widgets/tpr_charts_widget.dart';
import '../widgets/ipd_mar_widget.dart';
import '../widgets/ipd_fluid_balance_widget.dart';
import '../widgets/ipd_doctor_rounds_soap_widget.dart';
import '../widgets/ipd_automated_discharge_summary_widget.dart';
import '../widgets/bed_room_request_dialog.dart';
import '../utils/discard_dialog_helper.dart';
import '../utils/sidebar_state.dart';
import '../widgets/user_profile_dialog.dart';
import '../config/doctor_nav_config.dart';
import '../config/nurse_nav_config.dart';
import '../config/admin_nav_config.dart';
import '../providers/language_provider.dart';
import '../widgets/sample_barcode_widget.dart';
import '../utils/receipt_printer.dart';

class IPDPatientDetailPage extends StatefulWidget {
  final Map<String, dynamic> admission;

  const IPDPatientDetailPage({Key? key, required this.admission})
    : super(key: key);

  @override
  State<IPDPatientDetailPage> createState() => _IPDPatientDetailPageState();
}

class _IPDPatientDetailPageState extends State<IPDPatientDetailPage>
    with TickerProviderStateMixin {
  final IpdController _ipdController = IpdController();
  final OtController _otController = OtController();
  static int _activeDoctorTabIndex = 0;
  static int _activeNurseTabIndex = 0;
  late TabController _tabController;

  bool _isLoading = true;
  bool _isSimulating = false;
  String _userRole = 'Nurse';
  String _staffName = '';
  late Map<String, dynamic> _admissionData;

  Map<String, dynamic> _normalizeAdmission(Map<String, dynamic> raw) {
    final copy = Map<String, dynamic>.from(raw);
    if (copy['id'] == null && copy['admission_id'] != null) {
      copy['id'] = copy['admission_id'];
    }
    return copy;
  }

  int? get _admissionId {
    final raw = _admissionData['id'] ?? _admissionData['admission_id'];
    if (raw is int) return raw;
    return int.tryParse(raw?.toString() ?? '');
  }

  // Data Lists
  List<Map<String, dynamic>> _prescriptions = [];
  List<Map<String, dynamic>> _medicationLogs = [];
  List<Map<String, dynamic>> _vitalsHistory = [];
  List<Map<String, dynamic>> _icuAlerts = [];
  List<Map<String, dynamic>> _progressNotes = [];
  List<Map<String, dynamic>> _labOrders = [];
  List<Map<String, dynamic>> _fluidRecords = [];
  Map<String, dynamic> _fluidSummary = {};
  List<Map<String, dynamic>> _otRecoveryCases = [];
  List<String> _medicineCatalog = [];
  final Set<int> _expandedLabOrderIds = {};
  bool _hasCheckedInitialShift = false;

  // Prescription Form Controllers
  final _prescFormKey = GlobalKey<FormState>();
  final _medNameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _freqController = TextEditingController();
  final _routeController = TextEditingController();
  final _durController = TextEditingController();
  final _instructionsController = TextEditingController();

  // Vitals Form Controllers
  bool _isSubmittingVitals = false;
  final _vitalsFormKey = GlobalKey<FormState>();
  final _bpSystolicController = TextEditingController();
  final _bpDiastolicController = TextEditingController();
  final _tempController = TextEditingController();
  final _pulseController = TextEditingController();
  final _spo2Controller = TextEditingController();
  final _respRateController = TextEditingController();

  // Progress Note Form Controllers
  final _progFormKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  final _changesController = TextEditingController();
  final _obsController = TextEditingController();

  // Lab Order Form Controllers
  final _labFormKey = GlobalKey<FormState>();
  final _testNameController = TextEditingController();

  // Discharge Form Controllers
  final _dischargeFormKey = GlobalKey<FormState>();
  final _finalDiagController = TextEditingController();
  final _treatmentSumController = TextEditingController();
  final _medPlanController = TextEditingController();

  // Medication Administration Form Controllers
  final _medAdminFormKey = GlobalKey<FormState>();
  String? _selectedPrescriptionId;
  String _selectedMedStatus = 'Given'; // Given, Missed, Delayed
  final _medRemarksController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _admissionData = _normalizeAdmission(widget.admission);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    _userRole = auth.user?.role ?? 'Nurse';
    _staffName = auth.user?.fullname ?? 'Staff Member';

    final isDoctorView = _userRole == 'Doctor' || _userRole == 'Admin' || _userRole == 'Super Admin';
    final tabCount = isDoctorView ? 9 : 6;
    final bool openedFromIcuAlert =
        _admissionData['alert_id'] != null || _admissionData['alert_type'] != null;
    final int initTab = openedFromIcuAlert
        ? (isDoctorView ? 7 : 5)
        : (isDoctorView && _activeDoctorTabIndex >= 0 && _activeDoctorTabIndex < tabCount)
            ? _activeDoctorTabIndex
            : (_activeNurseTabIndex >= 0 && _activeNurseTabIndex < tabCount)
                ? _activeNurseTabIndex
                : 0;
    _tabController = TabController(length: tabCount, vsync: this, initialIndex: initTab);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        if (isDoctorView) {
          _activeDoctorTabIndex = _tabController.index;
        } else {
          _activeNurseTabIndex = _tabController.index;
        }
      }
    });

    _loadAllData();
    _loadMedicineCatalog();
  }

  @override
  void didUpdateWidget(covariant IPDPatientDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId = oldWidget.admission['id'] ?? oldWidget.admission['admission_id'];
    final newId = widget.admission['id'] ?? widget.admission['admission_id'];
    if (oldId != newId) {
      _admissionData = _normalizeAdmission(widget.admission);
      _hasCheckedInitialShift = false;
      _loadAllData();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _medNameController.dispose();
    _dosageController.dispose();
    _freqController.dispose();
    _routeController.dispose();
    _durController.dispose();
    _instructionsController.dispose();
    _bpSystolicController.dispose();
    _bpDiastolicController.dispose();
    _tempController.dispose();
    _pulseController.dispose();
    _spo2Controller.dispose();
    _respRateController.dispose();
    _noteController.dispose();
    _changesController.dispose();
    _obsController.dispose();
    _testNameController.dispose();

    _finalDiagController.dispose();
    _treatmentSumController.dispose();
    _medPlanController.dispose();
    _medRemarksController.dispose();
    super.dispose();
  }

  String _safeFormatDate(dynamic dateVal, {String pattern = 'dd/MM/yyyy hh:mm a', String fallback = '--'}) {
    if (dateVal == null) return fallback;
    try {
      final dt = dateVal is DateTime ? dateVal : DateTime.parse(dateVal.toString());
      return DateFormat(pattern).format(dt.toLocal());
    } catch (_) {
      return dateVal.toString();
    }
  }

  Future<void> _loadAllData({bool isSilent = false}) async {
    if (!isSilent || (_prescriptions.isEmpty && _vitalsHistory.isEmpty && _fluidRecords.isEmpty)) {
      if (mounted) setState(() => _isLoading = true);
    }
    final int? admissionId = _admissionId;
    if (admissionId == null) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }

    // Hydrate full admission record when navigated from notification metadata
    if (_admissionData['status'] == null || _admissionData['admission_date'] == null) {
      try {
        final admissions = await _ipdController.fetchAdmissions();
        final match = admissions.where(
          (a) => a['id']?.toString() == admissionId.toString(),
        );
        if (match.isNotEmpty && mounted) {
          setState(() {
            _admissionData = {
              ..._admissionData,
              ...match.first,
            };
          });
        }
      } catch (e) {
        debugPrint('Error hydrating admission details: $e');
      }
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final user = auth.user;

    // Enforce shift allocation checks for Nurse role only on initial page entry
    if (_userRole == 'Nurse' && user != null && !_hasCheckedInitialShift) {
      _hasCheckedInitialShift = true;
      try {
        final _shiftCtrl = NurseShiftController();
        final res = await _shiftCtrl.fetchActiveShift(nurseId: user.id);
        List<String> assignedWards = [];
        if (res['success'] == true && res['active'] == true) {
          final List data = res['data'] ?? [];
          for (final w in data) {
            if (w['assigned_nurse_id']?.toString() == user.id.toString()) {
              final wType = w['ward_type']?.toString();
              if (wType != null) {
                assignedWards.add(wType);
              }
            }
          }
        }

        // Parse assigned nurse from reason_for_admission
        final String rawReason = _admissionData['reason_for_admission'] ?? '';
        String? assignedNurse;
        if (rawReason.startsWith('[Assigned Nurse: ')) {
          final endIdx = rawReason.indexOf(']');
          if (endIdx != -1) {
            assignedNurse = rawReason.substring(17, endIdx).trim().toLowerCase();
          }
        }
        final isAssignedToMe = assignedNurse != null && 
            assignedNurse == user.fullname.trim().toLowerCase();

        // Only restrict if shifts are active and nurse is assigned to a different ward
        if (assignedWards.isNotEmpty && !assignedWards.contains(_admissionData['ward_type']) && !isAssignedToMe) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                margin: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                content: Text(
                  'Access Denied: You are assigned to ${assignedWards.join(", ")}, but this patient is in ${_admissionData['ward_type']}. (Active Shift is applicable only for IPD)',
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
                backgroundColor: Colors.red,
              ),
            );
            _goBack();
          }
          return;
        }
      } catch (e) {
        debugPrint('Error verifying ward assignment: $e');
      }
    }

    try {
      final int? patientId = int.tryParse((_admissionData['patient_id'] ?? '').toString());
      final futures = await Future.wait([
        _ipdController.fetchPrescriptions(admissionId),
        _ipdController.fetchMedicationLogs(admissionId),
        _ipdController.fetchVitals(admissionId),
        _ipdController.fetchIcuAlerts(admissionId),
        _ipdController.fetchProgressNotes(admissionId),
        _ipdController.fetchLabOrders(admissionId),
        _ipdController.fetchFluidBalance(admissionId),
        patientId != null ? _otController.fetchPatientOtCasesRaw(patientId) : Future.value(<Map<String, dynamic>>[]),
      ]);

      if (mounted) {
        setState(() {
          _prescriptions = (futures[0] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          _medicationLogs = (futures[1] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          _vitalsHistory = (futures[2] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          _icuAlerts = (futures[3] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          _progressNotes = (futures[4] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          _labOrders = (futures[5] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          final fluidData = futures[6] is Map ? Map<String, dynamic>.from(futures[6] as Map) : <String, dynamic>{};
          _fluidRecords = List<Map<String, dynamic>>.from((fluidData['records'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)));
          _fluidSummary = Map<String, dynamic>.from(fluidData['summary'] as Map? ?? {});
          _otRecoveryCases = (futures[7] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading patient data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadMedicineCatalog() async {
    try {
      final baseUrl = ApiEndpoints.baseUrl;
      final response = await ApiService.get('$baseUrl/inventory/medicine-catalog?in_stock_only=true');
      final body = ApiService.decodeJsonResponse(response);
      if (body['success'] == true && mounted) {
        final data = body['data'] as List<dynamic>;
        setState(() {
          _medicineCatalog = data.map((item) => item['name'].toString()).toList();
        });
      }
    } catch (e) {
      debugPrint('Error loading medicine catalog: $e');
    }
  }

  // Check if a vital value is abnormal to flag visually
  bool _isVitalAbnormal(String type, dynamic value) {
    if (value == null) return false;
    num? parsedValue;
    if (value is num) {
      parsedValue = value;
    } else if (value is String) {
      parsedValue = num.tryParse(value);
    }
    if (parsedValue == null) return false;

    if (type == 'SPO2' && parsedValue < 90) return true;
    if (type == 'BP_SYS' && (parsedValue < 90 || parsedValue > 160))
      return true;
    if (type == 'TEMP' && parsedValue > 101) return true;
    if (type == 'PULSE' && (parsedValue < 50 || parsedValue > 120)) return true;
    return false;
  }

  String? _validateFrequency(String? val) {
    if (val == null || val.trim().isEmpty) {
      return 'Frequency is required';
    }
    final clean = val.trim();
    if (RegExp(r'^\d{2,}$').hasMatch(clean)) {
      return 'Invalid frequency. Continuous numeric values are not allowed (use 1-0-1, OD, BD, TDS, etc.)';
    }
    final isPattern = RegExp(r'^\d(-\d){0,3}$').hasMatch(clean);
    final validNames = [
      'od', 'bd', 'tds', 'qid', 'sos', 'stat', 'prn', 'hs',
      'once daily', 'twice daily', 'thrice daily', 'four times daily',
      'as needed', 'at bedtime', 'q4h', 'q6h', 'q8h', 'q12h',
      'as prescribed', 'as directed', 'as advised', 'per order',
      'daily', 'weekly'
    ];
    final cleanLower = clean.toLowerCase();
    final isNamed = validNames.any((name) => cleanLower == name || cleanLower.contains(name));

    if (!isPattern && !isNamed) {
      return 'Invalid frequency. Please select from options or use format like 1-0-1.';
    }
    return null;
  }

  String? _validateDosage(String? val) {
    if (val == null || val.trim().isEmpty) {
      return 'Dosage required (e.g. 500mg, 10ml)';
    }
    final clean = val.trim();
    // Must contain at least one numeric digit
    if (!RegExp(r'[0-9]').hasMatch(clean)) {
      return 'Must include numeric quantity (e.g. 500mg)';
    }
    if (!RegExp(r'^[0-9]+(?:\.[0-9]+)?(?:\s*[/]\s*[0-9]+)?\s*[a-zA-Z/.]*$').hasMatch(clean) &&
        !RegExp(r'^[0-9\s/.]+[a-zA-Z\s]*$').hasMatch(clean)) {
      return 'Invalid dosage (e.g. 500mg, 10ml)';
    }
    return null;
  }

  String? _validateDuration(String? val) {
    if (val == null || val.trim().isEmpty) {
      return 'Duration required (e.g. 5 Days, 1 Week)';
    }
    final clean = val.trim();
    final validTerms = ['stat', 'sos', 'prn', 'single dose', 'once', 'ongoing', 'as directed', 'continuous', 'immediately'];
    if (validTerms.contains(clean.toLowerCase())) {
      return null;
    }
    if (!RegExp(r'[0-9]').hasMatch(clean)) {
      return 'Must include numeric value (e.g. 5 Days)';
    }
    final validDurRegex = RegExp(r'^[0-9]+\s*(days?|weeks?|months?|hours?|hrs?|d|w|m|h)?$', caseSensitive: false);
    if (!validDurRegex.hasMatch(clean)) {
      return 'Invalid duration format (e.g. 5 Days)';
    }
    return null;
  }

  // --- ACTIONS ---

  Future<void> _addPrescription() async {
    if (!_prescFormKey.currentState!.validate()) return;

    final dosageErr = _validateDosage(_dosageController.text);
    if (dosageErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(dosageErr), backgroundColor: AppTheme.dangerColor),
      );
      return;
    }

    final durErr = _validateDuration(_durController.text);
    if (durErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(durErr), backgroundColor: AppTheme.dangerColor),
      );
      return;
    }

    final medName = _medNameController.text.trim();
    if (medName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select or enter a valid medicine name.'),
          backgroundColor: AppTheme.dangerColor,
        ),
      );
      return;
    }

    try {
      await _ipdController.createPrescription(widget.admission['id'], {
        'patient_id': widget.admission['patient_id'],
        'doctor_name': _staffName,
        'medicine_name': _medNameController.text.trim(),
        'dosage': _dosageController.text.trim(),
        'frequency': _freqController.text.trim(),
        'route': _routeController.text.trim(),
        'duration': _durController.text.trim(),
        'instructions': _instructionsController.text.trim(),
      });

      _medNameController.clear();
      _dosageController.clear();
      _freqController.clear();
      _routeController.clear();
      _durController.clear();
      _instructionsController.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Prescription added successfully!'),
          backgroundColor: Colors.green,
        ),
      );
      _loadAllData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _stopPrescription(int id) async {
    try {
      await _ipdController.stopPrescription(id);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Prescription stopped!'),
          backgroundColor: Colors.orange,
        ),
      );
      _loadAllData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _submitMedicationLog({
    required int prescriptionId,
    required String status,
    required String remarks,
    String? administeredAt,
  }) async {
    try {
      final Map<String, dynamic> payload = {
        'prescription_id': prescriptionId,
        'patient_id': widget.admission['patient_id'],
        'nurse_name': _staffName,
        'status': status,
        'remarks': remarks,
      };
      if (administeredAt != null) {
        payload['administered_at'] = administeredAt;
      }
      await _ipdController.createMedicationLog(widget.admission['id'], payload);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Medication recorded as "$status" in MAR!'),
            backgroundColor: Colors.green,
          ),
        );
      }
      _loadAllData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showMedicationDeviationDialog(Map<String, dynamic> prescription) {
    final remarksController = TextEditingController();
    String selectedStatus = 'Missed';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            bool isDirty() => remarksController.text.trim().isNotEmpty || selectedStatus != 'Missed';

            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, result) {
                if (didPop) return;
                DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: isDirty());
              },
              child: AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                title: Row(
                  children: const [
                    Icon(Icons.warning_amber_rounded, color: Colors.orange),
                    SizedBox(width: 10),
                    Text('Record Medication Deviation'),
                  ],
                ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Medicine: ${prescription['medicine_name']}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Select Status',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: selectedStatus,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Missed', child: Text('Missed')),
                      DropdownMenuItem(
                        value: 'Delayed',
                        child: Text('Delayed'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setStateDialog(() {
                          selectedStatus = val;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Remarks / Reason',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: remarksController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText:
                          'Enter reason (e.g. Patient asleep, NPO, Refused...)',
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: isDirty()),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    _submitMedicationLog(
                      prescriptionId: prescription['id'],
                      status: selectedStatus,
                      remarks: remarksController.text.trim(),
                    );
                  },
                  child: const Text('Log Deviation'),
                ),
              ],
            ),
          );
        },
      );
    },
  );
  }

  Future<void> _submitVitals() async {
    if (_isSubmittingVitals) return;
    if (!_vitalsFormKey.currentState!.validate()) return;

    setState(() => _isSubmittingVitals = true);

    try {
      await _ipdController.createVitals(widget.admission['id'], {
        'patient_id': widget.admission['patient_id'],
        'blood_pressure_systolic': int.tryParse(
          _bpSystolicController.text.trim(),
        ),
        'blood_pressure_diastolic': int.tryParse(
          _bpDiastolicController.text.trim(),
        ),
        'temperature': double.tryParse(_tempController.text.trim()),
        'pulse': int.tryParse(_pulseController.text.trim()),
        'spo2': int.tryParse(_spo2Controller.text.trim()),
        'respiratory_rate': int.tryParse(_respRateController.text.trim()),
      });

      _bpSystolicController.clear();
      _bpDiastolicController.clear();
      _tempController.clear();
      _pulseController.clear();
      _spo2Controller.clear();
      _respRateController.clear();
      _vitalsFormKey.currentState?.reset();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vitals recorded successfully!'),
          backgroundColor: Colors.green,
        ),
      );
      _loadAllData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmittingVitals = false);
      }
    }
  }

  Future<void> _acknowledgeAlert(int id) async {
    final currentUser = Provider.of<AuthProvider>(context, listen: false).user;
    final userName = currentUser?.fullname ?? (_userRole.isNotEmpty ? _userRole : 'Clinical Staff');
    try {
      await _ipdController.acknowledgeIcuAlert(id, acknowledgedBy: userName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Critical alert acknowledged successfully!'),
            backgroundColor: Color(0xFF2563EB),
          ),
        );
      }
      _loadAllData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error acknowledging alert: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _resolveAlert(int id) async {
    final currentUser = Provider.of<AuthProvider>(context, listen: false).user;
    final userName = currentUser?.fullname ?? (_userRole.isNotEmpty ? _userRole : 'Clinical Staff');
    try {
      await _ipdController.resolveIcuAlert(id, resolvedBy: userName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Alert marked as resolved!'),
            backgroundColor: Colors.green,
          ),
        );
      }
      _loadAllData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error resolving alert: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _simulateVitals({
    required double spo2,
    required double systolic,
    required double diastolic,
    required double temp,
    required double pulse,
    required double respRate,
    required String description,
  }) async {
    setState(() => _isSimulating = true);
    try {
      final admissionId = widget.admission['id'];
      final patientId = widget.admission['patient_id'];

      await _ipdController.createVitals(admissionId, {
        'patient_id': patientId,
        'spo2': spo2,
        'blood_pressure_systolic': systolic,
        'blood_pressure_diastolic': diastolic,
        'temperature': temp,
        'pulse': pulse,
        'respiratory_rate': respRate,
        'reason_for_visit': 'ICU Telemetry: $description',
      });

      await _loadAllData();

      if (mounted) {
        final activeAlerts = _icuAlerts.where((a) => a['status'] == 'Active').toList();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Telemetry Logged: $description.' +
              (activeAlerts.isNotEmpty
                  ? ' ⚠️ Critical Alert Triggered: ${activeAlerts.first['alert_message']}'
                  : ' Vitals within safe range.'),
            ),
            backgroundColor: activeAlerts.isNotEmpty ? Colors.red : Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Simulation failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSimulating = false);
      }
    }
  }

  Future<void> _submitProgressNote() async {
    if (!_progFormKey.currentState!.validate()) return;

    final String enteredNotes = _noteController.text.trim();
    final String enteredObs = _obsController.text.trim();

    if (enteredNotes.isEmpty && enteredObs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter nursing notes or observations.'),
          backgroundColor: AppTheme.dangerColor,
        ),
      );
      return;
    }

    try {
      final String bpText = _bpSystolicController.text.trim();
      final String tempText = _tempController.text.trim();
      final String pulseText = _pulseController.text.trim();
      final String sugarText = _spo2Controller.text.trim();

      await _ipdController.createProgressNote(widget.admission['id'], {
        'patient_id': widget.admission['patient_id'],
        'doctor_name': _staffName,
        'nurse_name': _staffName,
        'notes': enteredNotes.isNotEmpty ? enteredNotes : enteredObs,
        'observation': enteredObs.isNotEmpty ? enteredObs : enteredNotes,
        'treatment_changes': _changesController.text.trim(),
        'blood_pressure': bpText.isNotEmpty ? bpText : '--',
        'temperature': tempText.isNotEmpty ? tempText : '--',
        'pulse': pulseText.isNotEmpty ? pulseText : '--',
        'sugar_level': sugarText.isNotEmpty ? sugarText : '--',
        'vitals_snapshot': {
          'blood_pressure': bpText.isNotEmpty ? bpText : '--',
          'temperature': tempText.isNotEmpty ? tempText : '--',
          'pulse': pulseText.isNotEmpty ? pulseText : '--',
          'sugar_level': sugarText.isNotEmpty ? sugarText : '--',
        },
      });

      // Also save vitals if any vital field is filled (e.g. from the Nursing Notes tab)
      if (bpText.isNotEmpty || tempText.isNotEmpty || pulseText.isNotEmpty || sugarText.isNotEmpty) {
        int? sys;
        int? dia;
        if (bpText.isNotEmpty) {
          if (bpText.contains('/')) {
            final parts = bpText.split('/');
            sys = int.tryParse(parts[0].trim());
            dia = int.tryParse(parts[1].trim());
          } else {
            sys = int.tryParse(bpText);
          }
        }

        try {
          await _ipdController.createVitals(widget.admission['id'], {
            'patient_id': widget.admission['patient_id'],
            'blood_pressure_systolic': sys,
            'blood_pressure_diastolic': dia,
            'temperature': double.tryParse(tempText),
            'pulse': int.tryParse(pulseText),
            'sugar_level': double.tryParse(sugarText) ?? int.tryParse(sugarText),
          });
        } catch (vitalsErr) {
          debugPrint('Notice: patient_vitals record error: $vitalsErr');
        }

        _bpSystolicController.clear();
        _tempController.clear();
        _pulseController.clear();
        _spo2Controller.clear();
      }

      _noteController.clear();
      _changesController.clear();
      _obsController.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Note and vitals recorded successfully!'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadAllData(isSilent: true);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _submitLabOrder() async {
    if (!_labFormKey.currentState!.validate()) return;

    try {
      await _ipdController.createLabOrder(widget.admission['id'], {
        'patient_id': widget.admission['patient_id'],
        'test_name': _testNameController.text.trim(),
        'doctor_name': _staffName,
      });

      _testNameController.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lab test ordered successfully!'),
          backgroundColor: Colors.green,
        ),
      );
      _loadAllData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error ordering test: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _updateLabStatus(int id, String status) async {
    try {
      await _ipdController.updateLabOrderStatus(id, {'status': status});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lab status updated to: $status'),
          backgroundColor: Colors.green,
        ),
      );
      _loadAllData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating status: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _goBack() {
    try {
      final path = GoRouterState.of(context).matchedLocation;
      if (path == AppRoutes.nurseIpdMonitoring) {
        context.go(AppRoutes.nurseIpd);
      } else if (path == AppRoutes.doctorIpdMonitoring) {
        context.go(AppRoutes.doctorIpd);
      } else if (Navigator.of(context).canPop()) {
        Navigator.pop(context, true);
      } else if (path.startsWith('/nurse')) {
        context.go(AppRoutes.nurseIpd);
      } else if (path.startsWith('/doctor')) {
        context.go(AppRoutes.doctorIpd);
      } else {
        context.go(AppRoutes.adminIpd);
      }
    } catch (_) {
      if (Navigator.of(context).canPop()) {
        Navigator.pop(context, true);
      } else {
        context.go(AppRoutes.nurseIpd);
      }
    }
  }

  Future<void> _executeDischarge() async {
    if (!_dischargeFormKey.currentState!.validate()) return;

    try {
      await _ipdController.dischargePatient(
        widget.admission['id'],
        '',
        finalDiagnosis: _finalDiagController.text.trim(),
        treatmentSummary: _treatmentSumController.text.trim(),
        medicationPlan: _medPlanController.text.trim(),
      );

      _finalDiagController.clear();
      _treatmentSumController.clear();
      _medPlanController.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Patient successfully discharged!'),
          backgroundColor: Colors.green,
        ),
      );
      _goBack();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error discharging: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // --- RENDER METHODS ---

  bool _isCatalogMenuExpanded = false;

  String _translateRoleSidebarLabel(BuildContext context, String label, {bool isDoctor = false, bool isAdmin = false, bool isSubItem = false}) {
    if (isDoctor) {
      final lower = label.toLowerCase();
      if (lower == 'dashboard') return context.tr('dashboard', fallback: label);
      if (lower == 'patients' || lower.contains('patient')) return context.tr('patients', fallback: label);
      if (lower == 'profile' || lower.contains('profile')) return context.tr('profile', fallback: label);
      if (lower.contains('ipd')) return context.tr('ipd_management', fallback: label);
      if (lower.contains('speech') || lower.contains('dictation')) return 'Speech-to-Text (OT)';
      if (lower.contains('ot')) return context.tr('ot_management', fallback: label);
      if (lower.contains('lab')) return context.tr('laboratory', fallback: label);
      if (lower.contains('home visit') || lower.contains('home care')) return context.tr('home_visit_care', fallback: label);
      return label;
    }
    if (isAdmin) {
      if (isSubItem) return label;
      final lower = label.trim().toLowerCase();
      if (lower.contains('billing') || lower.contains('invoice')) return label;
      if (lower == 'home visit care' || lower.contains('home visit')) {
        final isTamil = Provider.of<LanguageProvider>(context).isTamil;
        return isTamil ? 'வீட்டுப் பராமரிப்பு சேவை' : label;
      }
      return label;
    }
    final lower = label.toLowerCase();
    if (lower.contains('home visit')) {
      final isTamil = Provider.of<LanguageProvider>(context).isTamil;
      return isTamil ? 'வீட்டுப் பராமரிப்பு வருகை' : label;
    }
    return label;
  }

  String _doctorRouteForIndex(int index) {
    switch (index) {
      case 0:
        return AppRoutes.doctorDashboard;
      case 1:
        return AppRoutes.doctorPatients;
      case 2:
        return AppRoutes.doctorProfile;
      case 3:
        return AppRoutes.doctorIpd;
      case 4:
        return AppRoutes.doctorOt;
      case 5:
        return AppRoutes.doctorOt;
      case 6:
        return AppRoutes.doctorLabReports;
      case 7:
        return AppRoutes.doctorPatientRegistry;
      case 8:
        return AppRoutes.doctorAppointments;
      default:
        return AppRoutes.doctorDashboard;
    }
  }

  String _nurseRouteForIndex(int index) {
    switch (index) {
      case 0:
        return AppRoutes.nurseDashboard;
      case 1:
        return AppRoutes.nursePatients;
      case 2:
        return AppRoutes.nurseAppointments;
      case 3:
        return AppRoutes.nurseDoctors;
      case 4:
        return AppRoutes.nurseProfile;
      case 5:
        return AppRoutes.nurseOpd;
      case 6:
        return AppRoutes.nurseIpd;
      case 7:
        return AppRoutes.nurseOt;
      case 8:
        return AppRoutes.nurseDocAppointments;
      case 9:
        return AppRoutes.nurseHomeVisits;
      default:
        return AppRoutes.nurseDashboard;
    }
  }

  String _adminRouteForIndex(int index) {
    switch (index) {
      case 0:
        return AppRoutes.adminDashboard;
      case 1:
        return AppRoutes.adminUsers;
      case 2:
        return AppRoutes.adminPatients;
      case 3:
        return AppRoutes.adminSettings;
      case 4:
        return AppRoutes.adminAppointments;
      case 5:
        return AppRoutes.adminOpd;
      case 6:
        return AppRoutes.adminIpd;
      case 7:
        return AppRoutes.adminOt;
      case 8:
        return AppRoutes.adminShifts;
      case 9:
        return AppRoutes.adminIcu;
      case 10:
        return AppRoutes.adminBilling;
      case 11:
        return AppRoutes.adminInventory;
      case 12:
        return AppRoutes.adminHomeVisits;
      case 13:
        return AppRoutes.adminMedicationCatalog;
      case 14:
        return AppRoutes.adminHomeVisitConsumables;
      case 15:
        return AppRoutes.adminCarriedKitItems;
      case 16:
        return AppRoutes.adminIpdBeds;
      case 17:
        return AppRoutes.adminBillingServices;
      case 18:
        return AppRoutes.adminLabTestsMaster;
      case 19:
        return AppRoutes.adminSpecializations;
      case 20:
        return AppRoutes.adminDbInitialization;
      case 21:
        return AppRoutes.adminDepartments;
      case 22:
        return AppRoutes.adminOperationTheatres;
      case 23:
        return AppRoutes.adminNurseShifts;
      case 24:
        return AppRoutes.adminRegionalAddress;
      default:
        return AppRoutes.adminDashboard;
    }
  }

  void _navigateSidebarRoute(String routePath, {bool isMobile = false}) {
    final router = GoRouter.of(context);
    final scaffoldState = Scaffold.maybeOf(context);
    if (isMobile && scaffoldState != null && scaffoldState.isDrawerOpen) {
      Navigator.of(context).pop();
    }
    if (ModalRoute.of(context) is PageRoute && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    router.go(routePath);
  }

  Widget _buildSidebarItem(
    IconData icon,
    String label,
    String routePath,
    bool isSelected, {
    bool isCollapsed = false,
    bool isMobile = false,
    bool isSubItem = false,
    bool isDoctor = false,
    bool isNurse = false,
    bool isAdmin = false,
  }) {
    final displayLabel = _translateRoleSidebarLabel(
      context,
      label,
      isDoctor: isDoctor,
      isAdmin: isAdmin,
      isSubItem: isSubItem,
    );

    return Tooltip(
      message: displayLabel,
      waitDuration: const Duration(milliseconds: 200),
      preferBelow: false,
      verticalOffset: 20,
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      textStyle: const TextStyle(
        color: Colors.white,
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
      ),
      child: InkWell(
        onTap: () => _navigateSidebarRoute(routePath, isMobile: isMobile),
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: EdgeInsets.symmetric(
            horizontal: isCollapsed ? 8 : (isSubItem ? 16 : 12),
            vertical: isCollapsed ? 3 : (isSubItem ? 1 : 2),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: isCollapsed ? 0 : (isSubItem ? 12 : 14),
            vertical: isCollapsed ? 10 : (isSubItem ? 9 : 11),
          ),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: isCollapsed
              ? Center(
                  child: Icon(
                    icon,
                    color: isSelected ? Colors.white : AppTheme.getTextSecondaryColor(context),
                    size: 20,
                  ),
                )
              : Row(
                  children: [
                    if (isSubItem) const SizedBox(width: 12),
                    Icon(
                      icon,
                      color: isSelected ? Colors.white : AppTheme.getTextSecondaryColor(context),
                      size: isSubItem ? 18 : 20,
                    ),
                    SizedBox(width: isNurse ? 12 : (isAdmin ? 14 : 16)),
                    Expanded(
                      child: Text(
                        displayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isSelected ? Colors.white : AppTheme.getTextPrimaryColor(context),
                          fontSize: isDoctor ? 15 : (isSubItem ? 13 : (isNurse ? 13.5 : 14)),
                          fontWeight: isDoctor
                              ? (isSelected ? FontWeight.bold : FontWeight.w500)
                              : (isSelected ? FontWeight.bold : (isSubItem ? FontWeight.w600 : FontWeight.bold)),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildAdminCatalogParentMenu({bool isMobile = false, bool isCollapsed = false}) {
    if (isCollapsed) {
      return Tooltip(
        message: 'Master Catalog',
        preferBelow: false,
        child: InkWell(
          onTap: () {
            setState(() {
              SidebarState.setCollapsed(false);
              _isCatalogMenuExpanded = true;
            });
          },
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Icon(
                Icons.menu_book_outlined,
                color: AppTheme.getTextSecondaryColor(context),
                size: 20,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () {
            setState(() {
              _isCatalogMenuExpanded = !_isCatalogMenuExpanded;
            });
          },
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.menu_book_outlined,
                  color: AppTheme.getTextSecondaryColor(context),
                  size: 20,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'Master Catalog',
                    style: TextStyle(
                      color: AppTheme.getTextPrimaryColor(context),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                Icon(
                  _isCatalogMenuExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                  color: AppTheme.getTextSecondaryColor(context),
                  size: 18,
                ),
              ],
            ),
          ),
        ),
        if (_isCatalogMenuExpanded)
          Column(
            children: AdminNavConfig.getVisibleCatalogSubItems()
                .map(
                  (subItem) => _buildSidebarItem(
                    subItem.icon,
                    subItem.label,
                    _adminRouteForIndex(subItem.index),
                    false,
                    isMobile: isMobile,
                    isCollapsed: false,
                    isSubItem: true,
                    isAdmin: true,
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  Widget _buildRoleSidebar({bool isMobile = false}) {
    final user = Provider.of<AuthProvider>(context).user;
    final role = user?.role ?? _userRole;
    final bool isAdmin =
        role == 'Admin' || role == 'Supervisor' || role == 'Super Admin';
    final bool isDoctor = role == 'Doctor' || role == 'Anaesthetist';
    final bool isDark = AppTheme.isDark(context);

    return ValueListenableBuilder<bool>(
      valueListenable: SidebarState.isCollapsed,
      builder: (context, isSidebarCollapsed, _) {
        final effectiveCollapsed = isMobile ? false : isSidebarCollapsed;
        final width =
            isMobile ? double.infinity : (effectiveCollapsed ? 76.0 : 275.0);

        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          width: width,
          margin: isMobile
              ? EdgeInsets.zero
              : (effectiveCollapsed
                  ? const EdgeInsets.fromLTRB(10, 16, 6, 16)
                  : const EdgeInsets.fromLTRB(16, 16, 8, 16)),
          decoration: BoxDecoration(
            color: AppTheme.getCardColor(context),
            borderRadius: isMobile ? BorderRadius.zero : BorderRadius.circular(20),
            border: isMobile ? null : Border.all(color: AppTheme.getBorderColor(context)),
            boxShadow: isDark || isMobile
                ? []
                : [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: ClipRect(
            child: LayoutBuilder(
              builder: (context, sidebarBox) {
                final showCollapsed =
                    effectiveCollapsed || (!isMobile && sidebarBox.maxWidth < 210);

                List<Widget> navWidgets;
                if (isDoctor) {
                  navWidgets = DoctorNavConfig.getVisibleNavItems(user)
                      .map(
                        (item) => _buildSidebarItem(
                          item.icon,
                          item.label,
                          _doctorRouteForIndex(item.index),
                          item.index == 3, // IPD Management
                          isMobile: isMobile,
                          isCollapsed: showCollapsed,
                          isDoctor: true,
                        ),
                      )
                      .toList();
                } else if (isAdmin) {
                  navWidgets = [
                    ...AdminNavConfig.getVisibleNavItems(user).map(
                      (item) => _buildSidebarItem(
                        item.icon,
                        item.label,
                        _adminRouteForIndex(item.index),
                        item.index == 6, // IPD Management
                        isMobile: isMobile,
                        isCollapsed: showCollapsed,
                        isAdmin: true,
                      ),
                    ),
                    if (AdminNavConfig.showMasterCatalog && (user?.hasPermission('manage_rbac') ?? false))
                      _buildAdminCatalogParentMenu(
                        isMobile: isMobile,
                        isCollapsed: showCollapsed,
                      ),
                  ];
                } else {
                  navWidgets = NurseNavConfig.getVisibleNavItems(user)
                      .map(
                        (item) => _buildSidebarItem(
                          item.icon,
                          item.label,
                          _nurseRouteForIndex(item.index),
                          item.index == 6, // IPD Management
                          isMobile: isMobile,
                          isCollapsed: showCollapsed,
                          isNurse: true,
                        ),
                      )
                      .toList();
                }

                return Column(
                  children: [
                    // Brand Header (matching Doctor / Nurse / Admin dashboards)
                    Container(
                      constraints: const BoxConstraints(minHeight: 70),
                      padding: EdgeInsets.symmetric(
                        horizontal: showCollapsed ? 8 : 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: AppTheme.getBorderColor(context).withOpacity(0.6),
                            width: 1,
                          ),
                        ),
                      ),
                      child: showCollapsed
                          ? Center(
                              child: Tooltip(
                                message: 'Expand Sidebar',
                                preferBelow: false,
                                child: InkWell(
                                  onTap: () => SidebarState.setCollapsed(false),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4.0),
                                    child: Image.asset(
                                      'assets/image/sriPonniLogo.png',
                                      width: 34,
                                      height: 34,
                                      errorBuilder: (_, __, ___) => const Icon(
                                        Icons.local_hospital_rounded,
                                        color: AppTheme.primaryColor,
                                        size: 28,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: Center(
                                    child: Image.asset(
                                      'assets/image/full_logo.png',
                                      width: 110,
                                      height: 80,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                                if (!isMobile)
                                  IconButton(
                                    onPressed: () =>
                                        SidebarState.setCollapsed(true),
                                    tooltip: 'Collapse Sidebar',
                                    icon: Icon(
                                      Icons.chevron_left_rounded,
                                      color: AppTheme.getTextSecondaryColor(context),
                                      size: 20,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    padding: EdgeInsets.zero,
                                  ),
                              ],
                            ),
                    ),

                    // Navigation Items (Scrollable)
                    Expanded(
                      child: ListView(
                        physics: const ClampingScrollPhysics(),
                        padding: EdgeInsets.symmetric(
                          horizontal: showCollapsed ? 4 : 0,
                          vertical: 10,
                        ),
                        children: navWidgets,
                      ),
                    ),

                    // Expand button when collapsed on desktop
                    if (showCollapsed && !isMobile)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: AppTheme.getBorderColor(context).withOpacity(0.6),
                            ),
                          ),
                        ),
                        child: Center(
                          child: IconButton(
                            onPressed: () => SidebarState.setCollapsed(false),
                            tooltip: 'Expand Sidebar',
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                            icon: const Icon(
                              Icons.chevron_right_rounded,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ),
                      ),

                    // User Profile Footer (matching Doctor / Nurse / Admin dashboards)
                    Container(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: AppTheme.getBorderColor(context),
                            width: 1,
                          ),
                        ),
                      ),
                      padding: EdgeInsets.symmetric(
                        horizontal: showCollapsed ? 8 : 16,
                        vertical: 14,
                      ),
                      child: Consumer<AuthProvider>(
                        builder: (context, auth, _) {
                          final u = auth.user;
                          if (u == null) return const SizedBox.shrink();
                          final displayName = u.rawFullname ?? u.fullname;
                          final initial = displayName.isNotEmpty
                              ? displayName[0].toUpperCase()
                              : '?';

                          if (showCollapsed) {
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Tooltip(
                                  message: '$displayName (${context.translateRole(u.role)})',
                                  preferBelow: false,
                                  child: InkWell(
                                    onTap: () => UserProfileDialog.show(context, u),
                                    borderRadius: BorderRadius.circular(18),
                                    child: CircleAvatar(
                                      backgroundColor: AppTheme.primaryColor,
                                      radius: 18,
                                      child: Text(
                                        initial,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Tooltip(
                                  message: 'Logout',
                                  preferBelow: false,
                                  child: IconButton(
                                    icon: Icon(
                                      Icons.logout,
                                      size: 18,
                                      color: AppTheme.getTextSecondaryColor(context),
                                    ),
                                    onPressed: () =>
                                        LogoutHelper.showLogoutConfirmation(
                                          context,
                                          auth,
                                        ),
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    padding: EdgeInsets.zero,
                                  ),
                                ),
                              ],
                            );
                          }

                          return Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => UserProfileDialog.show(context, u),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: AppTheme.primaryColor,
                                        radius: 18,
                                        child: Text(
                                          initial,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              displayName,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13,
                                                color: AppTheme.getTextPrimaryColor(context),
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              context.translateRole(u.role),
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: AppTheme.getTextSecondaryColor(context),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.logout,
                                  size: 18,
                                  color: AppTheme.getTextSecondaryColor(context),
                                ),
                                onPressed: () =>
                                    LogoutHelper.showLogoutConfirmation(
                                      context,
                                      auth,
                                    ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _showQuickSearchOverlay({
    required bool isDoctor,
    required bool isAdmin,
  }) async {
    List<Map<String, dynamic>> patientsJson = [];
    try {
      final list = await PatientController().fetchPatients();
      patientsJson = list.map((p) => p.toJson()).toList();
    } catch (_) {}
    if (!mounted) return;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Search',
      barrierColor: Colors.black.withOpacity(0.4),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (dialogCtx, anim1, anim2) {
        return SearchOverlay(
          patients: patientsJson,
          onNewPatient: () {
            Navigator.of(dialogCtx).pop();
            if (isAdmin) {
              context.go(AppRoutes.adminNewPatient);
            } else if (!isDoctor) {
              context.go(AppRoutes.nurseNewPatient);
            }
          },
          onBookAppointment: isDoctor
              ? null
              : (patientMap) {
                  Navigator.of(dialogCtx).pop();
                  context.go(
                    isAdmin
                        ? AppRoutes.adminAppointments
                        : AppRoutes.nurseBookAppointment,
                    extra: patientMap,
                  );
                },
        );
      },
      transitionBuilder: (dialogCtx, anim1, anim2, child) {
        return FadeTransition(
          opacity: anim1,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(anim1),
            child: child,
          ),
        );
      },
    );
  }

  Widget _buildTopNavbar(bool isMobile) {
    final isDark = AppTheme.isDark(context);
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    final role = user?.role ?? _userRole;
    final bool isAdmin =
        role == 'Admin' || role == 'Supervisor' || role == 'Super Admin';
    final bool isDoctor = role == 'Doctor' || role == 'Anaesthetist';

    return Container(
      decoration: const BoxDecoration(color: Colors.transparent),
      padding: EdgeInsets.only(
        left: isMobile ? 16 : 24,
        right: isMobile ? 16 : 24,
        top: isMobile ? (isDoctor ? 8 : 18) : 20,
        bottom: isMobile ? (isDoctor ? 6 : 8) : (isDoctor ? 8 : 0),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double width = constraints.maxWidth;
          final bool isCompact = width < 520;

          return Row(
            children: [
              if (isMobile) ...[
                Builder(
                  builder: (context) => IconButton(
                    icon: Icon(
                      Icons.menu,
                      color: AppTheme.getTextPrimaryColor(context),
                    ),
                    onPressed: () => Scaffold.of(context).openDrawer(),
                  ),
                ),
                const SizedBox(width: 4),
              ],

              // Search Pill (matching Dashboard / Nurse / Admin top bar)
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    onTap: () => _showQuickSearchOverlay(
                      isDoctor: isDoctor,
                      isAdmin: isAdmin,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      height: 40,
                      constraints: isDoctor ? const BoxConstraints(maxWidth: 380) : const BoxConstraints(),
                      decoration: BoxDecoration(
                        color: AppTheme.getCardColor(context),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppTheme.getBorderColor(context),
                          width: 1.2,
                        ),
                        boxShadow: isDark
                            ? []
                            : [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.04),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search,
                            size: 18,
                            color: AppTheme.getTextSecondaryColor(context),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              context.tr(
                                'search_anything',
                                fallback: isCompact ? 'Search...' : 'Search anything...',
                              ),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isDoctor ? 13.5 : 14,
                                color: AppTheme.getTextSecondaryColor(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              SizedBox(width: isDoctor ? (isCompact ? 4 : 12) : 8),
              AppTopBarActions(
                showClock: isDoctor ? !isCompact : !isMobile,
                liveClockWidget: const LiveClock(isDark: false),
                showSettings: !isDoctor,
                showLanguageToggle: false,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPatientInfoBar() {
    final adm = _admissionData;
    final patientName = adm['patient_name'] ?? 'IPD Patient';
    final wardType = adm['ward_type'] ?? '--';
    final bedNumber = adm['bed_number'] ?? '--';
    final status = adm['status'] ?? 'Admitted';
    final bool isMobile = MediaQuery.of(context).size.width < 900;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: isMobile ? 8 : 12,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: AppTheme.borderColor, width: 1),
        ),
      ),
      child: Row(
        children: [
          // Back button
          InkWell(
            onTap: _goBack,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.backgroundColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: const Icon(
                Icons.arrow_back,
                size: 18,
                color: AppTheme.primaryColor,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Patient Info
          Expanded(
            child: isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              patientName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimaryColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: status == 'Admitted'
                                  ? AppTheme.successBg
                                  : status == 'Discharged'
                                      ? Colors.grey.shade100
                                      : AppTheme.warningBg,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: status == 'Admitted'
                                    ? AppTheme.successColor
                                    : status == 'Discharged'
                                        ? Colors.grey
                                        : AppTheme.warningColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.bed_outlined, size: 13, color: Colors.grey.shade500),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Bed $bedNumber • $wardType',
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Text(
                        patientName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Icon(Icons.bed_outlined, size: 14, color: Colors.grey.shade500),
                      const SizedBox(width: 4),
                      Text(
                        'Bed $bedNumber • $wardType',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: status == 'Admitted'
                              ? AppTheme.successBg
                              : status == 'Discharged'
                                  ? Colors.grey.shade100
                                  : AppTheme.warningBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: status == 'Admitted'
                                ? AppTheme.successColor
                                : status == 'Discharged'
                                    ? Colors.grey
                                    : AppTheme.warningColor,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          // Bed/Room Request button
          ElevatedButton.icon(
            onPressed: () => BedRoomRequestDialog.show(
              context,
              initialPatient: _admissionData,
              patientId: _admissionData['patient_id'],
              patientName: _admissionData['patient_name'],
              patientGender: _admissionData['gender'],
              patientAge: _admissionData['age'],
              patientPhone: _admissionData['phone'],
              onSuccess: _loadAllData,
            ),
            icon: const Icon(Icons.hotel_outlined, size: 17, color: Colors.white),
            label: Text(
              isMobile ? 'Bed Req.' : 'Bed/Room Request',
              style: const TextStyle(
                fontSize: 13,
                color: Colors.white,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16, vertical: isMobile ? 8 : 10),
              minimumSize: Size(0, isMobile ? 36 : 38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Refresh button
          Container(
            height: isMobile ? 36 : 38,
            width: isMobile ? 36 : 38,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.2)),
            ),
            child: IconButton(
              icon: const Icon(
                Icons.refresh,
                size: 18,
                color: AppTheme.primaryColor,
              ),
              padding: EdgeInsets.zero,
              tooltip: 'Refresh data',
              onPressed: _loadAllData,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = MediaQuery.of(context).size.width < 900;

    if (_admissionId == null) {
      return Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: AppTheme.getBackgroundColor(context),
        drawer: isMobile ? Drawer(child: _buildRoleSidebar(isMobile: true)) : null,
        body: SafeArea(
          bottom: false,
          child: Row(
            children: [
              if (!isMobile) _buildRoleSidebar(isMobile: false),
              Expanded(
                child: Column(
                  children: [
                    _buildTopNavbar(isMobile),
                    Expanded(
                      child: Center(
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 480),
                          margin: const EdgeInsets.all(24),
                          padding: const EdgeInsets.all(32),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppTheme.borderColor),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.04),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor.withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.hotel_class_outlined,
                                  color: AppTheme.primaryColor,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(height: 20),
                              const Text(
                                'No Inpatient Admission Selected',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimaryColor,
                                ),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Please open the Nursing Station by selecting an admitted patient card from the IPD Management dashboard.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textSecondaryColor,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 24),
                              ElevatedButton.icon(
                                onPressed: _goBack,
                                icon: const Icon(Icons.arrow_back, size: 16),
                                label: const Text('Back to IPD Management'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primaryColor,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final doctorTabs = [
      const Tab(text: 'Overview'),
      const Tab(text: 'Vitals & TPR'),
      const Tab(text: 'Fluid (I/O)'),
      const Tab(text: 'Daily Rounds (SOAP)'),
      const Tab(text: 'Prescription'),
      const Tab(text: 'Nurse Notes & eMAR'),
      const Tab(text: 'Lab Reports'),
      const Tab(text: 'ICU Monitoring'),
      const Tab(text: 'Discharge Summary'),
    ];

    final nurseTabs = [
      Tab(text: context.tr('tab_vitals_entry', fallback: 'Vitals Entry')),
      const Tab(text: 'Fluid (I/O)'),
      Tab(text: context.tr('tab_medication_admin', fallback: 'Medication Admin')),
      Tab(text: context.tr('tab_nursing_notes', fallback: 'Nursing Notes')),
      Tab(text: context.tr('tab_lab_coordination', fallback: 'Lab Coordination')),
      Tab(text: context.tr('tab_icu_alerts', fallback: 'ICU Alerts')),
    ];

    final Widget contentArea = Column(
      children: [
        // Top Navbar (dashboard style)
        _buildTopNavbar(isMobile),
        // Patient Info Bar & Tabs Card
        Container(
          margin: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 8, isMobile ? 16 : 24, 0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildPatientInfoBar(),
              Container(
                width: double.infinity,
                color: Colors.white,
                child: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  labelColor: AppTheme.primaryColor,
                  unselectedLabelColor: AppTheme.textSecondaryColor,
                  indicatorColor: AppTheme.primaryColor,
                  indicatorWeight: 3,
                  labelStyle: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.normal,
                  ),
                  tabs: (_userRole == 'Doctor' || _userRole == 'Admin' || _userRole == 'Super Admin') ? doctorTabs : nurseTabs,
                ),
              ),
            ],
          ),
        ),
        // Tab Body
        Expanded(
          child: (_isLoading &&
                  _prescriptions.isEmpty &&
                  _vitalsHistory.isEmpty &&
                  _fluidRecords.isEmpty &&
                  _progressNotes.isEmpty)
              ? const Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.primaryColor,
                  ),
                )
              : TabBarView(
                  controller: _tabController,
                  children: (_userRole == 'Doctor' || _userRole == 'Admin' || _userRole == 'Super Admin')
                      ? [
                          _buildOverviewTab(),
                          _buildDoctorVitalsTab(),
                          _buildFluidBalanceTab(),
                          _buildDoctorProgressNotesTab(),
                          _buildDoctorPrescriptionTab(),
                          _buildDoctorNurseNotesTab(),
                          _buildDoctorLabTab(),
                          _buildDoctorIcuTab(),
                          _buildDoctorDischargeTab(),
                        ]
                      : [
                          _buildNurseVitalsEntryTab(),
                          _buildFluidBalanceTab(),
                          _buildNurseMedAdminTab(),
                          _buildNurseNotesTab(),
                          _buildNurseLabTab(),
                          _buildNurseIcuTab(),
                        ],
                ),
        ),
      ],
    );

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppTheme.getBackgroundColor(context),
      drawer: isMobile ? Drawer(child: _buildRoleSidebar(isMobile: true)) : null,
      appBar: null,
      body: SafeArea(
        bottom: false,
        child: Row(
          children: [
            if (!isMobile) _buildRoleSidebar(isMobile: false),
            Expanded(child: contentArea),
          ],
        ),
      ),
    );
  }

  // --- DOCTOR & SHARED TABS ---

  Widget _buildOverviewTab() {
    final adm = _admissionData;
    final bool isMobile = MediaQuery.of(context).size.width < 900;

    final dateStr = _safeFormatDate(adm['admission_date']);

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 20 : 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // TOP HEADER
              isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.local_hospital,
                                color: AppTheme.primaryColor,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Active Admission Details',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Patient admission info',
                                    style: TextStyle(
                                      color: Colors.grey,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(Icons.check_circle, color: Colors.green, size: 14),
                                SizedBox(width: 6),
                                Text(
                                  'Admitted',
                                  style: TextStyle(
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.local_hospital,
                            color: AppTheme.primaryColor,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Active Admission Details',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Current patient admission information',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            children: const [
                              Icon(Icons.check_circle, color: Colors.green, size: 16),
                              SizedBox(width: 6),
                              Text(
                                'Admitted',
                                style: TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

              const SizedBox(height: 30),

              // PATIENT CARD
              isMobile
                  ? Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppTheme.primaryColor,
                            Color(0xFF0A75BC),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.primaryColor.withOpacity(0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.35),
                                    width: 2,
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 24,
                                  backgroundColor: Colors.white,
                                  child: Text(
                                    (adm['patient_name'] ?? 'P')
                                        .toString()
                                        .substring(0, 1)
                                        .toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryColor,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      adm['patient_name'] ?? '--',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 3),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.18),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'ID: ${adm['patient_display_id'] ?? '--'}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildCompactMetaItem(
                                  Icons.person_outline,
                                  '${adm['patient_age']} Yrs',
                                ),
                                Container(
                                  width: 1,
                                  height: 16,
                                  color: Colors.white24,
                                ),
                                _buildCompactMetaItem(
                                  Icons.wc,
                                  adm['patient_gender'] ?? '--',
                                ),
                                Container(
                                  width: 1,
                                  height: 16,
                                  color: Colors.white24,
                                ),
                                _buildCompactMetaItem(
                                  Icons.bed_outlined,
                                  'Bed ${adm['bed_number'] ?? '--'}',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  : Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppTheme.primaryColor,
                            AppTheme.primaryColor.withOpacity(0.8),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundColor: Colors.white,
                            child: Text(
                              adm['patient_name']
                                  .toString()
                                  .substring(0, 1)
                                  .toUpperCase(),
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  adm['patient_name'] ?? '--',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 10,
                                  children: [
                                    _buildInfoBadge(
                                      Icons.badge_outlined,
                                      adm['patient_display_id'] ?? '--',
                                    ),
                                    _buildInfoBadge(
                                      Icons.person_outline,
                                      '${adm['patient_age']} Years',
                                    ),
                                    _buildInfoBadge(
                                      Icons.wc,
                                      adm['patient_gender'] ?? '--',
                                    ),
                                    _buildInfoBadge(
                                      Icons.bed_outlined,
                                      adm['bed_number'] ?? '--',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

              const SizedBox(height: 30),

              // DETAILS GRID
              isMobile
                  ? Column(
                      children: [
                        _buildOverviewTile(
                          'Admission Type',
                          adm['ward_type'] == 'ICU' ? 'ICU' : 'IPD',
                          Icons.local_hospital_outlined,
                        ),
                        const SizedBox(height: 12),
                        _buildOverviewTile(
                          'Date of Admission',
                          dateStr,
                          Icons.calendar_today_outlined,
                        ),
                        const SizedBox(height: 12),
                        _buildOverviewTile(
                          'Treating Doctor',
                          adm['doctor_name'] ?? '--',
                          Icons.person_outline,
                          subtitle: adm['doctor_display_id'],
                        ),
                        const SizedBox(height: 12),
                        _buildOverviewTile(
                          'Room / Bed',
                          '${adm['bed_number']} (${adm['ward_type']})',
                          Icons.hotel_outlined,
                        ),
                      ],
                    )
                  : GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 18,
                      crossAxisSpacing: 18,
                      childAspectRatio: 3.5,
                      children: [
                        _buildOverviewTile(
                          'Admission Type',
                          adm['ward_type'] == 'ICU' ? 'ICU' : 'IPD',
                          Icons.local_hospital_outlined,
                        ),
                        _buildOverviewTile(
                          'Date of Admission',
                          dateStr,
                          Icons.calendar_today_outlined,
                        ),
                        _buildOverviewTile(
                          'Treating Doctor',
                          adm['doctor_name'] ?? '--',
                          Icons.person_outline,
                          subtitle: adm['doctor_display_id'],
                        ),
                        _buildOverviewTile(
                          'Room / Bed',
                          '${adm['bed_number']} (${adm['ward_type']})',
                          Icons.hotel_outlined,
                        ),
                      ],
                    ),

              const SizedBox(height: 24),

              // REASON
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.orange.shade100),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange.shade700),

                    const SizedBox(width: 14),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Reason For Admission',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade900,
                            ),
                          ),

                          const SizedBox(height: 8),

                          Text(
                            adm['reason_for_admission'] ?? '--',
                            style: TextStyle(
                              height: 1.5,
                              color: Colors.orange.shade900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              ..._buildOtRecoveryHandoverSection(),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _parseStringListField(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) return raw.map((e) => e.toString()).where((s) => s.trim().isNotEmpty).toList();
    if (raw is String && raw.trim().startsWith('[')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) return decoded.map((e) => e.toString()).where((s) => s.trim().isNotEmpty).toList();
      } catch (_) {}
    }
    return [];
  }

  Map<String, dynamic> _parsePacJsonNotes(dynamic raw) {
    if (raw == null) return {};
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return {};
  }

  List<Widget> _buildOtRecoveryHandoverSection() {
    final relevantCases = _otRecoveryCases.where((c) {
      final status = (c['status'] ?? '').toString();
      final dest = (c['transfer_destination'] ?? '').toString().trim();
      final vitals = _parseStringListField(c['nurse_care_vitals_logs']);
      final meds = _parseStringListField(c['nurse_medications_administered']);
      final notes = _parseStringListField(c['doctor_progress_notes']);
      return status == 'Post-Op Monitoring' ||
          status == 'OT Case Closed' ||
          status == 'Surgery Completed' ||
          dest.isNotEmpty ||
          vitals.isNotEmpty ||
          meds.isNotEmpty ||
          notes.isNotEmpty;
    }).toList();

    if (relevantCases.isEmpty) return [];

    return [
      const SizedBox(height: 24),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.pink.shade50.withOpacity(0.45),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.pink.shade100),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.monitor_heart_outlined, color: Colors.pink.shade700, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'OT & PACU Recovery Handover (${relevantCases.length})',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: Colors.pink.shade900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...relevantCases.map((c) {
              final proc = (c['procedure_performed'] ?? c['surgery_type'] ?? 'Surgical Procedure').toString();
              final status = (c['status'] ?? '').toString();
              final dest = (c['transfer_destination'] ?? '').toString().trim();
              final bed = (c['transfer_details'] ?? '').toString().trim();
              final handover = (c['nursing_handover_notes'] ?? '').toString().trim();
              final postOpInst = (c['post_op_instructions'] ?? '').toString().trim();
              final pacData = _parsePacJsonNotes(c['anaesthesia_notes']);
              final consciousness = (pacData['consciousnessLevel'] ?? '').toString().trim();
              final painScore = (pacData['painScore'] ?? '').toString().trim();
              final pacuObs = (pacData['observations'] ?? '').toString().trim();
              final pacuInst = (pacData['postAnesthesiaInstructions'] ?? '').toString().trim();
              final vitals = _parseStringListField(c['nurse_care_vitals_logs']);
              final meds = _parseStringListField(c['nurse_medications_administered']);
              final docNotes = _parseStringListField(c['doctor_progress_notes']);

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.pink.shade100),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            proc,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.pink.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.pink.shade800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (dest.isNotEmpty)
                      _buildDetailRow('Recovery Unit', '$dest${bed.isNotEmpty ? " — Bed $bed" : ""}'),
                    if (consciousness.isNotEmpty || painScore.isNotEmpty)
                      _buildDetailRow(
                        'PACU Status',
                        '${consciousness.isNotEmpty ? "Consciousness: $consciousness" : ""}${consciousness.isNotEmpty && painScore.isNotEmpty ? " | " : ""}${painScore.isNotEmpty ? "Pain: $painScore/10" : ""}',
                      ),
                    if (pacuObs.isNotEmpty) _buildDetailRow('PACU Observations', pacuObs),
                    if (handover.isNotEmpty) _buildDetailRow('Nursing Handover', handover),
                    if (pacuInst.isNotEmpty) _buildDetailRow('Post-Anesthesia Inst.', pacuInst),
                    if (postOpInst.isNotEmpty) _buildDetailRow('Post-Op Instructions', postOpInst),
                    if (vitals.isNotEmpty)
                      _buildDetailRow('Recovery Vitals', vitals.map((v) => '• $v').join('\n')),
                    if (meds.isNotEmpty)
                      _buildDetailRow('Recovery Medications', meds.map((m) => '• $m').join('\n')),
                    if (docNotes.isNotEmpty)
                      _buildDetailRow('Doctor Notes', docNotes.map((n) => '• $n').join('\n')),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    ];
  }

  Widget _buildOverviewTile(String title, String value, IconData icon, {String? subtitle}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppTheme.primaryColor, size: 20),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),

                const SizedBox(height: 4),

                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),

                if (subtitle != null && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppTheme.textSecondaryColor,
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBadge(IconData icon, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 15),

          const SizedBox(width: 6),

          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactMetaItem(IconData icon, String value) {
    return Flexible(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white.withOpacity(0.9)),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    final bool isMobile = MediaQuery.of(context).size.width < 900;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: isMobile ? 120 : 180,
            child: Text(
              '$label:',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVitalsHistoryList({
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    EdgeInsets padding = const EdgeInsets.all(24),
  }) {
    if (_vitalsHistory.isEmpty) {
      return _buildEmptyState('No vitals logged yet.', Icons.monitor_heart);
    }

    return ListView.builder(
      padding: padding,
      shrinkWrap: shrinkWrap,
      physics: physics,
      itemCount: _vitalsHistory.length,
      itemBuilder: (context, index) {
        final v = _vitalsHistory[index];
        final recordedAt = _safeFormatDate(v['created_at']);

        final hasLowSpo2 =
            v['spo2'] != null && _isVitalAbnormal('SPO2', v['spo2']);
        final hasAbnormalBP =
            v['blood_pressure_systolic'] != null &&
            _isVitalAbnormal('BP_SYS', v['blood_pressure_systolic']);
        final hasFever =
            v['temperature'] != null &&
            _isVitalAbnormal('TEMP', v['temperature']);

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: (hasLowSpo2 || hasAbnormalBP || hasFever)
                  ? Colors.red.shade200
                  : Colors.grey.shade200,
              width: (hasLowSpo2 || hasAbnormalBP || hasFever) ? 1.5 : 1,
            ),
          ),
          margin: const EdgeInsets.only(bottom: 16),
          color: (hasLowSpo2 || hasAbnormalBP || hasFever)
              ? Colors.red.shade50.withOpacity(0.5)
              : Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        'Recorded on: $recordedAt',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (hasLowSpo2 || hasAbnormalBP || hasFever) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'ABNORMAL',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const Divider(height: 20),
                Wrap(
                  spacing: 24,
                  runSpacing: 12,
                  children: [
                    _buildVitalParam(
                      'BP',
                      '${v['blood_pressure_systolic'] ?? '--'}/${v['blood_pressure_diastolic'] ?? '--'} mmHg',
                      hasAbnormalBP,
                    ),
                    _buildVitalParam(
                      'Temp',
                      '${v['temperature'] ?? '--'} °F',
                      hasFever,
                    ),
                    _buildVitalParam(
                      'Pulse',
                      '${v['pulse'] ?? '--'} bpm',
                      v['pulse'] != null &&
                          _isVitalAbnormal('PULSE', v['pulse']),
                    ),
                    _buildVitalParam(
                      'SPO2',
                      '${v['spo2'] ?? '--'} %',
                      hasLowSpo2,
                    ),
                    _buildVitalParam(
                      'Resp Rate',
                      '${v['respiratory_rate'] ?? '--'} bpm',
                      false,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDoctorVitalsTab() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.of(context).size.width < 900 ? 16 : 24),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 1300),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TprChartsWidget(
                vitals: _vitalsHistory,
                isMobile: MediaQuery.of(context).size.width < 900,
                onLogVitalsPressed: _showDoctorAddVitalsDialog,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDoctorAddVitalsDialog() {
    final sysCtrl = TextEditingController();
    final diaCtrl = TextEditingController();
    final tempCtrl = TextEditingController();
    final pulseCtrl = TextEditingController();
    final respCtrl = TextEditingController();
    final spo2Ctrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    InputDecoration buildDeco(String label, String hint, String unit) {
      return InputDecoration(
        label: AppTheme.requiredLabel('$label *'),
        hintText: hint,
        suffixText: unit,
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppTheme.dangerColor)),
        focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppTheme.dangerColor, width: 1.5)),
      );
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) {
        bool isDirty() {
          return sysCtrl.text.isNotEmpty ||
              diaCtrl.text.isNotEmpty ||
              tempCtrl.text.isNotEmpty ||
              pulseCtrl.text.isNotEmpty ||
              respCtrl.text.isNotEmpty ||
              spo2Ctrl.text.isNotEmpty;
        }

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            DiscardDialogHelper.handleCancelOrDismiss(dlgCtx, isDirty: isDirty());
          },
          child: Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Container(
              width: 520,
              padding: const EdgeInsets.all(24),
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.monitor_heart, color: AppTheme.primaryColor, size: 22),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Record Clinical Vitals (TPR)',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(dlgCtx, isDirty: isDirty()),
                        ),
                      ],
                    ),
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: tempCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: VitalsValidator.tempFormatters,
                          decoration: buildDeco('Temperature', '98.6', '°F'),
                          validator: (val) => VitalsValidator.validateTemperature(val, required: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: pulseCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: VitalsValidator.pulseFormatters,
                          decoration: buildDeco('Pulse', '72', 'bpm'),
                          validator: (val) => VitalsValidator.validatePulse(val, required: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: respCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: VitalsValidator.respFormatters,
                          decoration: buildDeco('Respiration', '16', '/min'),
                          validator: (val) => VitalsValidator.validateRespiration(val, required: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: spo2Ctrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: VitalsValidator.spo2Formatters,
                          decoration: buildDeco('SpO2', '98', '%'),
                          validator: (val) => VitalsValidator.validateSpo2(val, required: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: sysCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: VitalsValidator.sysFormatters,
                          decoration: buildDeco('Systolic BP', '120', 'mmHg'),
                          validator: (val) => VitalsValidator.validateSystolic(val, required: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: diaCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: VitalsValidator.diaFormatters,
                          decoration: buildDeco('Diastolic BP', '80', 'mmHg'),
                          validator: (val) => VitalsValidator.validateDiastolic(
                            val,
                            systolicText: sysCtrl.text,
                            required: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(dlgCtx, isDirty: isDirty()),
                        style: AppTheme.cancelButton,
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        style: AppTheme.primaryButton,
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          Navigator.of(dlgCtx).pop();
                          try {
                            await _ipdController.createVitals(widget.admission['id'], {
                              'patient_id': widget.admission['patient_id'],
                              'temperature': double.tryParse(tempCtrl.text.trim()),
                              'pulse': int.tryParse(pulseCtrl.text.trim()),
                              'respiratory_rate': int.tryParse(respCtrl.text.trim()),
                              'spo2': int.tryParse(spo2Ctrl.text.trim()),
                              'blood_pressure_systolic': int.tryParse(sysCtrl.text.trim()),
                              'blood_pressure_diastolic': int.tryParse(diaCtrl.text.trim()),
                            });
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Vitals recorded successfully!'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                            _loadAllData();
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                              );
                            }
                          }
                        },
                        child: const Text('Save Vitals'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
  Widget _buildVitalParam(String label, String value, bool isAbnormal) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade500,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: isAbnormal ? Colors.red : Colors.black,
          ),
        ),
      ],
    );
  }
  Widget _buildDoctorPrescriptionTab() {
    final bool isMobile = MediaQuery.of(context).size.width < 900;

    final Widget formCard = Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Form(
          key: _prescFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.medication_outlined,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'New Prescription',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Create medication prescription for patient',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 30),

              // MEDICINE NAME
              CustomDropdownSearch(
                label: 'Medicine Name',
                value: _medNameController.text.isEmpty ? null : _medNameController.text,
                dropdownItems: _medicineCatalog,
                hint: 'Select or search medicine',
                allowFreeText: true,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'Medicine Name is required';
                  return null;
                },
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _medNameController.text = val;
                      // Auto-extract and populate dosage if found in catalog name
                      final match = RegExp(r'\d+\s*(?:mg/ml|IU/ml|mg|mcg|g|ml|IU)', caseSensitive: false).firstMatch(val);
                      if (match != null) {
                        _dosageController.text = match.group(0) ?? '';
                      }
                    });
                  }
                },
              ),

              const SizedBox(height: 20),

              // DOSAGE + FREQUENCY
              isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildPrescriptionField(
                          controller: _dosageController,
                          label: 'Dosage',
                          hint: 'e.g. 500mg, 1 tablet, 10ml',
                          icon: Icons.scale_outlined,
                          maxLength: 20,
                          readOnly: false,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s/.]')),
                          ],
                          validator: _validateDosage,
                        ),
                        const SizedBox(height: 16),
                        CustomDropdownSearch(
                          label: 'Frequency',
                          hint: 'Select or enter frequency',
                          value: _freqController.text.isEmpty ? null : _freqController.text,
                          dropdownItems: const [
                            '1-0-1',
                            '1-0-0',
                            '0-0-1',
                            '1-1-1',
                            '1-1-1-1',
                            '0-1-0',
                            'Once daily (OD)',
                            'Twice daily (BD)',
                            'Thrice daily (TDS)',
                            'Four times daily (QID)',
                            'As needed (PRN / SOS)',
                            'As prescribed',
                            'As directed',
                            'STAT (Immediately)',
                            'At bedtime (HS)',
                            'Every 4 hours (Q4H)',
                            'Every 6 hours (Q6H)',
                            'Every 8 hours (Q8H)',
                            'Every 12 hours (Q12H)',
                          ],
                          allowFreeText: true,
                          maxLength: 25,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s\-/()]')),
                          ],
                          validator: _validateFrequency,
                          onChanged: (val) {
                            if (val != null) setState(() => _freqController.text = val);
                          },
                        ),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildPrescriptionField(
                            controller: _dosageController,
                            label: 'Dosage',
                            hint: 'e.g. 500mg, 1 tablet, 10ml',
                            icon: Icons.scale_outlined,
                            maxLength: 20,
                            readOnly: false,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s/.]')),
                            ],
                            validator: _validateDosage,
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: CustomDropdownSearch(
                            label: 'Frequency',
                            hint: 'Select or enter frequency',
                            value: _freqController.text.isEmpty ? null : _freqController.text,
                            dropdownItems: const [
                              '1-0-1',
                              '1-0-0',
                              '0-0-1',
                              '1-1-1',
                              '1-1-1-1',
                              '0-1-0',
                              'Once daily (OD)',
                              'Twice daily (BD)',
                              'Thrice daily (TDS)',
                              'Four times daily (QID)',
                              'As needed (PRN / SOS)',
                              'As prescribed',
                              'As directed',
                              'STAT (Immediately)',
                              'At bedtime (HS)',
                              'Every 4 hours (Q4H)',
                              'Every 6 hours (Q6H)',
                              'Every 8 hours (Q8H)',
                              'Every 12 hours (Q12H)',
                            ],
                            allowFreeText: true,
                            maxLength: 25,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s\-/()]')),
                            ],
                            validator: _validateFrequency,
                            onChanged: (val) {
                              if (val != null) setState(() => _freqController.text = val);
                            },
                          ),
                        ),
                      ],
                    ),

              const SizedBox(height: 20),

              // ROUTE + DURATION
              isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CustomDropdownSearch(
                          label: 'Route',
                          hint: 'Select predefined route',
                          value: _routeController.text.isEmpty ? null : _routeController.text,
                          dropdownItems: const [
                            'Oral',
                            'IV (Intravenous)',
                            'IM (Intramuscular)',
                            'SC (Subcutaneous)',
                            'Inhalation',
                            'Topical',
                            'Sublingual',
                            'Rectal',
                            'Nasogastric (Ryle\'s Tube)',
                            'Intradermal',
                            'Ophthalmic',
                            'Otic',
                            'Nasal',
                          ],
                          allowFreeText: false,
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'Route is required';
                            return null;
                          },
                          onChanged: (val) {
                            if (val != null) setState(() => _routeController.text = val);
                          },
                        ),
                        const SizedBox(height: 16),
                        _buildPrescriptionField(
                          controller: _durController,
                          label: 'Duration',
                          hint: '5 Days',
                          icon: Icons.calendar_today_outlined,
                          maxLength: 15,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s]')),
                          ],
                          validator: _validateDuration,
                        ),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: CustomDropdownSearch(
                            label: 'Route',
                            hint: 'Select predefined route',
                            value: _routeController.text.isEmpty ? null : _routeController.text,
                            dropdownItems: const [
                              'Oral',
                              'IV (Intravenous)',
                              'IM (Intramuscular)',
                              'SC (Subcutaneous)',
                              'Inhalation',
                              'Topical',
                              'Sublingual',
                              'Rectal',
                              'Nasogastric (Ryle\'s Tube)',
                              'Intradermal',
                              'Ophthalmic',
                              'Otic',
                              'Nasal',
                            ],
                            allowFreeText: false,
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) return 'Route is required';
                              return null;
                            },
                            onChanged: (val) {
                              if (val != null) setState(() => _routeController.text = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: _buildPrescriptionField(
                            controller: _durController,
                            label: 'Duration',
                            hint: '5 Days',
                            icon: Icons.calendar_today_outlined,
                            maxLength: 15,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s]')),
                            ],
                            validator: _validateDuration,
                          ),
                        ),
                      ],
                    ),

              const SizedBox(height: 24),
              // INSTRUCTIONS
              const Text(
                'Special Instructions',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 8),

              TextFormField(
                controller: _instructionsController,
                maxLines: 5,
                maxLength: 255,
                decoration: InputDecoration(
                  hintText: 'Enter special medication instructions...',
                  alignLabelWithHint: true,
                  counterText: '',
                  prefixIcon: const Padding(
                    padding: EdgeInsets.only(bottom: 90),
                    child: Icon(
                      Icons.description_outlined,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: AppTheme.primaryColor,
                      width: 1.5,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 30),

              // BUTTON
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _addPrescription,
                  icon: const Icon(Icons.add),
                  label: const Text(
                    'Add Medicine',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final Widget listCard = Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.list_alt_outlined,
                    color: Colors.green,
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Active Prescriptions',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Currently active patient medications',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 24),

            if (_prescriptions.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 70),
                child: Column(
                  children: [
                    Icon(
                      Icons.medication_outlined,
                      size: 70,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No active prescriptions',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              ..._prescriptions.map((prescription) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 18),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // TOP ROW
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Colors.green.withOpacity(
                              0.1,
                            ),
                            child: const Icon(
                              Icons.medication,
                              color: Colors.green,
                            ),
                          ),

                          const SizedBox(width: 12),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  prescription['medicine_name'] ?? '--',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${prescription['dosage']} • ${prescription['frequency']}',
                                  style: TextStyle(
                                    color: Colors.grey.shade700,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: prescription['status'] == 'Active'
                                  ? Colors.green.shade50
                                  : Colors.red.shade50,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              prescription['status'] ?? '--',
                              style: TextStyle(
                                color:
                                    prescription['status'] == 'Active'
                                    ? Colors.green
                                    : Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _buildPrescriptionChip(
                            'Route',
                            prescription['route'] ?? '--',
                            Icons.route_outlined,
                          ),
                          _buildPrescriptionChip(
                            'Duration',
                            prescription['duration'] ?? '--',
                            Icons.calendar_today_outlined,
                          ),
                        ],
                      ),

                      if ((prescription['instructions'] ?? '')
                          .toString()
                          .isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 18),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.grey.shade200,
                              ),
                            ),
                            child: Text(
                              prescription['instructions'],
                              style: const TextStyle(height: 1.5),
                            ),
                          ),
                        ),

                      const SizedBox(height: 18),

                      if (prescription['status'] == 'Active')
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _stopPrescription(prescription['id']),
                            icon: const Icon(
                              Icons.stop_circle_outlined,
                              size: 18,
                              color: Colors.red,
                            ),
                            label: const Text(
                              'Stop Prescription',
                              style: TextStyle(color: Colors.red),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.red),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                formCard,
                const SizedBox(height: 24),
                listCard,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: formCard),
                const SizedBox(width: 24),
                Expanded(flex: 6, child: listCard),
              ],
            ),
    );
  }

  Widget _buildPrescriptionField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
    bool readOnly = false,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          maxLength: maxLength,
          readOnly: readOnly,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            errorMaxLines: 3,
            errorStyle: const TextStyle(fontSize: 11, height: 1.25, overflow: TextOverflow.visible),
            counterText: maxLength != null ? '' : null,
            prefixIcon: Icon(icon, color: AppTheme.primaryColor, size: 18),
            filled: true,
            fillColor: readOnly ? Colors.grey.shade200 : const Color(0xFFF1F5F9),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: readOnly ? Colors.grey.shade300 : AppTheme.primaryColor,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppTheme.dangerColor),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppTheme.dangerColor, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
  Widget _buildPrescriptionChip(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppTheme.primaryColor),
          const SizedBox(width: 6),
          Text(
            '$title: $value',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildDoctorNurseNotesTab() {
    List<dynamic> nurseUpdates = [];
    try {
      final du = widget.admission['daily_updates'];
      if (du != null) {
        nurseUpdates = du is List ? du : jsonDecode(du);
      }
    } catch (_) {}

    final bool isMobile = MediaQuery.of(context).size.width < 900;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 1300),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Inpatient Medication Administration Record (eMAR)
              IpdMarWidget(
                admission: _admissionData,
                prescriptions: _prescriptions,
                medicationLogs: _medicationLogs,
                currentNurseName: _staffName,
                isMobile: isMobile,
                onRefresh: _loadAllData,
                onAdministerDose: ({
                  required int prescriptionId,
                  required String status,
                  required String remarks,
                  String? administeredAt,
                }) async {
                  await _submitMedicationLog(
                    prescriptionId: prescriptionId,
                    status: status,
                    remarks: remarks,
                    administeredAt: administeredAt,
                  );
                },
              ),
              const SizedBox(height: 24),

              // Shift Nursing Updates List
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: AppTheme.cardShadow,
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.notes_rounded, color: AppTheme.primaryColor, size: 20),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Shift Nursing Notes & Observations',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 16),

                    if (_progressNotes.isEmpty && nurseUpdates.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        alignment: Alignment.center,
                        child: const Text('No nursing notes recorded for this admission yet.'),
                      )
                    else ...[
                      ..._progressNotes.map((note) {
                        String date = '--';
                        if (note['created_at'] != null) {
                          final parsed = DateTime.tryParse(note['created_at'].toString());
                          if (parsed != null) {
                            date = DateFormat('dd/MM/yyyy HH:mm').format(parsed.toLocal());
                          } else {
                            date = note['created_at'].toString();
                          }
                        }
                        final nurseAuthor = (note['doctor_name'] ?? 'Duty Nurse').toString();
                        final clinicalNotes = (note['notes'] ?? '').toString();
                        final obs = (note['observation'] ?? '').toString();
                        final changes = (note['treatment_changes'] ?? '').toString();

                        return Card(
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: Colors.grey.shade200),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 14,
                                          backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                                          child: const Icon(Icons.person, color: AppTheme.primaryColor, size: 16),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Recorded by Nurse: $nurseAuthor',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                        ),
                                      ],
                                    ),
                                    Text(date, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                  ],
                                ),
                                const Divider(height: 18),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _buildMiniVitalChip('BP', _resolveVitalFromNote(note, 'blood_pressure', ['blood_pressure', 'bp'], regexPattern: r'BP:?\s*([\d/]+)'), Icons.favorite_outline),
                                    _buildMiniVitalChip('Temp', _resolveVitalFromNote(note, 'temperature', ['temperature', 'temp'], regexPattern: r'Temp(?:erature)?:?\s*([\d.]+)'), Icons.thermostat_outlined),
                                    _buildMiniVitalChip('Pulse', _resolveVitalFromNote(note, 'pulse', ['pulse', 'hr'], regexPattern: r'Pulse:?\s*(\d+)'), Icons.monitor_heart_outlined),
                                    _buildMiniVitalChip('Sugar', _resolveVitalFromNote(note, 'sugar_level', ['sugar_level', 'sugar', 'glucose', 'spo2'], regexPattern: r'Sugar:?\s*(\d+)'), Icons.water_drop_outlined),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                if (clinicalNotes.isNotEmpty) ...[
                                  Text(
                                    'Clinical Notes & Observations:',
                                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.grey.shade700),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    clinicalNotes,
                                    style: const TextStyle(fontSize: 13, height: 1.4),
                                  ),
                                ],
                                if (obs.isNotEmpty && obs != clinicalNotes) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Specific Observation: $obs',
                                    style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 12),
                                  ),
                                ],
                                if (changes.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF3C7),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Treatment/Plan Changes: $changes',
                                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }),
                      ...nurseUpdates.map((u) {
                        final date = u['date'] != null
                            ? DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(u['date']).toLocal())
                            : '--';
                        return Card(
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: Colors.grey.shade200),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Recorded by Nurse: ${u['nurse_name'] ?? '--'}',
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(date, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                  ],
                                ),
                                const Divider(height: 20),
                                Wrap(
                                  spacing: 16,
                                  children: [
                                    Text('BP: ${u['blood_pressure'] ?? '--'}'),
                                    Text('Temp: ${u['temperature'] ?? '--'} °F'),
                                    Text('Pulse: ${u['pulse'] ?? '--'} bpm'),
                                    Text('Sugar: ${u['sugar_level'] ?? '--'} mg/dL'),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Observations:\n${u['notes'] ?? '--'}',
                                  style: const TextStyle(fontStyle: FontStyle.italic),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDoctorLabTab() {
    final bool isMobile = MediaQuery.of(context).size.width < 900;

    final Widget formCard = Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Form(
          key: _labFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.science_outlined,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Order Lab Test',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Create laboratory investigation orders',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 30),

              CustomDropdownSearch(
                label: 'Test Name',
                value: _testNameController.text.isEmpty
                    ? null
                    : _testNameController.text,
                hint: 'Select lab test',
                dropdownItems: const [
                  'Complete Blood Count (CBC)',
                  'Blood Sugar',
                  'Liver Function Test (LFT)',
                  'Renal Function Test (RFT)',
                  'Urine Routine',
                  'X-Ray',
                  'CT Scan',
                  'MRI Scan',
                  'ECG',
                ],
                onChanged: (value) {
                  setState(() {
                    _testNameController.text = value ?? '';
                  });
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select lab test';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 30),

              // BUTTON
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _submitLabOrder,
                  icon: const Icon(Icons.send),
                  label: const Text(
                    'Order Test',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final Widget historyCard = Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.history, color: Colors.green),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lab Test History',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Previously ordered laboratory tests',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 24),

            if (_labOrders.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 70),
                child: Column(
                  children: [
                    Icon(
                      Icons.science_outlined,
                      size: 70,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No lab tests ordered',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              ..._labOrders.map((lab) {
                final status = (lab['status'] ?? 'Pending').toString();
                final int labId = lab['id'] is int ? lab['id'] : int.parse(lab['id'].toString());
                final isExpanded = _expandedLabOrderIds.contains(labId);

                return Container(
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: status == 'Completed'
                        ? () {
                            setState(() {
                              if (isExpanded) {
                                _expandedLabOrderIds.remove(labId);
                              } else {
                                _expandedLabOrderIds.add(labId);
                              }
                            });
                          }
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // TOP ROW
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: Colors.green.withOpacity(
                                  0.1,
                                ),
                                child: const Icon(
                                  Icons.science,
                                  color: Colors.green,
                                ),
                              ),

                              const SizedBox(width: 12),

                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      lab['test_name'] ?? '--',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Ordered by Dr. ${lab['doctor_name'] ?? '--'}',
                                      style: TextStyle(
                                        color: Colors.grey.shade700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: status == 'Completed'
                                      ? Colors.green.shade50
                                      : status == 'In Progress'
                                      ? Colors.orange.shade50
                                      : Colors.blue.shade50,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  status,
                                  style: TextStyle(
                                    color: status == 'Completed'
                                        ? Colors.green
                                        : status == 'In Progress'
                                        ? Colors.orange
                                        : Colors.blue,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              if (status == 'Completed') ...[
                                const SizedBox(width: 8),
                                Icon(
                                  isExpanded ? Icons.expand_less : Icons.expand_more,
                                  color: Colors.grey.shade600,
                                  size: 20,
                                ),
                              ],
                            ],
                          ),

                          if (status != 'Completed' || isExpanded) ...[
                            const SizedBox(height: 18),

                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                _buildLabChip(
                                  'Ordered',
                                  lab['created_at'] != null
                                      ? DateFormat('dd/MM/yyyy').format(
                                          DateTime.parse(lab['created_at']).toLocal(),
                                        )
                                      : '--',
                                  Icons.calendar_today_outlined,
                                ),

                                _buildLabChip(
                                  'Status',
                                  status,
                                  Icons.info_outline,
                                ),

                                if ((lab['sample_barcode'] ?? '').toString().trim().isNotEmpty) ...[
                                  _buildLabChip(
                                    'Barcode',
                                    lab['sample_barcode'].toString(),
                                    Icons.qr_code_2,
                                  ),
                                  _buildLabChip(
                                    'Sample',
                                    '${lab['sample_type'] ?? 'Serum'} (${lab['sample_status'] ?? 'Barcode Generated'})',
                                    Icons.biotech_outlined,
                                  ),
                                ],
                              ],
                            ),

                            if ((lab['sample_barcode'] ?? '').toString().trim().isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      final samplePayload = {
                                        ...lab,
                                        'id': lab['lab_request_id'] ?? lab['id'],
                                        'patient_name': widget.admission['patient_name'] ?? 'Patient',
                                        'patient_display_id': widget.admission['patient_display_id'] ?? widget.admission['patient_id'] ?? '--',
                                        'patient_age': widget.admission['age'] ?? widget.admission['patient_age'],
                                        'patient_gender': widget.admission['gender'] ?? widget.admission['patient_gender'],
                                        'order_source': 'IPD',
                                        'ward_type': widget.admission['ward_type'],
                                        'bed_number': widget.admission['bed_number'],
                                      };
                                      printSampleBarcodeLabel(context: context, sample: samplePayload);
                                    },
                                    icon: const Icon(Icons.print_outlined, size: 15),
                                    label: const Text('Print Barcode', style: TextStyle(fontSize: 12)),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppTheme.primaryColor,
                                      side: BorderSide(color: AppTheme.primaryColor.withOpacity(0.45)),
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      minimumSize: const Size(0, 32),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () {
                                      final samplePayload = {
                                        ...lab,
                                        'id': lab['lab_request_id'] ?? lab['id'],
                                        'patient_name': widget.admission['patient_name'] ?? 'Patient',
                                        'patient_display_id': widget.admission['patient_display_id'] ?? widget.admission['patient_id'] ?? '--',
                                        'patient_age': widget.admission['age'] ?? widget.admission['patient_age'],
                                        'patient_gender': widget.admission['gender'] ?? widget.admission['patient_gender'],
                                        'order_source': 'IPD',
                                        'ward_type': widget.admission['ward_type'],
                                        'bed_number': widget.admission['bed_number'],
                                      };
                                      SampleBarcodeLabelDialog.show(context, sample: samplePayload);
                                    },
                                    icon: const Icon(Icons.qr_code_scanner, size: 15),
                                    label: const Text('View Barcode Label', style: TextStyle(fontSize: 12)),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppTheme.textSecondaryColor,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      minimumSize: const Size(0, 32),
                                    ),
                                  ),
                                ],
                              ),
                            ],

                            if (status == 'Completed') ...[
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.grey.shade200,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: const [
                                        Icon(
                                          Icons.description_outlined,
                                          size: 16,
                                          color: AppTheme.primaryColor,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          'Lab Results / Notes',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      (lab['result_notes'] ?? '')
                                              .toString()
                                              .isNotEmpty
                                          ? lab['result_notes']
                                          : 'No result notes entered.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey.shade800,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                formCard,
                const SizedBox(height: 24),
                historyCard,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: formCard),
                const SizedBox(width: 24),
                Expanded(flex: 6, child: historyCard),
              ],
            ),
    );
  }

  Widget _buildLabChip(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppTheme.primaryColor),
          const SizedBox(width: 6),
          Text(
            '$title: $value',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildFluidBalanceTab() {
    final bool isMobile = MediaQuery.of(context).size.width < 900;
    return IpdFluidBalanceWidget(
      admission: _admissionData,
      records: _fluidRecords,
      summary: _fluidSummary,
      currentStaffName: _staffName,
      isMobile: isMobile,
      onRefresh: () => _loadAllData(isSilent: true),
      onAddFluidLog: ({
        required String entryType,
        required String category,
        required double volumeMl,
        required String route,
        required String fluidDescription,
        required String shift,
        DateTime? recordedAt,
      }) async {
        await _ipdController.createFluidLog(widget.admission['id'], {
          'patient_id': widget.admission['patient_id'],
          'entry_type': entryType,
          'category': category,
          'volume_ml': volumeMl,
          'route': route,
          'fluid_description': fluidDescription,
          'recorded_by': _staffName,
          'recorded_at': (recordedAt ?? DateTime.now()).toIso8601String(),
          'shift': shift,
        });
        await _loadAllData(isSilent: true);
      },
      onDeleteFluidLog: (int logId) async {
        await _ipdController.deleteFluidLog(logId);
        await _loadAllData(isSilent: true);
      },
    );
  }

  Widget _buildDoctorProgressNotesTab() {
    final bool isMobile = MediaQuery.of(context).size.width < 900;
    final latestVitals = _vitalsHistory.isNotEmpty ? _vitalsHistory.first : null;
    return IpdDoctorRoundsSoapWidget(
      admission: _admissionData,
      rounds: _progressNotes,
      latestVitals: latestVitals,
      fluidSummary: _fluidSummary,
      currentDoctorName: _staffName,
      isMobile: isMobile,
      onRefresh: _loadAllData,
      onAddSoapRound: ({
        required String roundType,
        required String subjective,
        required String objective,
        required String assessment,
        String? plan,
        required Map<String, dynamic>? vitalsSnapshot,
        DateTime? roundDate,
      }) async {
        final planText = plan ?? '';
        await _ipdController.createSoapRound(widget.admission['id'], {
          'patient_id': widget.admission['patient_id'],
          'doctor_name': _staffName,
          'note': 'Daily Round (' + roundType + '): S: ' + subjective + ' | O: ' + objective + ' | A: ' + assessment + ' | P: ' + planText,
          'changes_in_treatment': planText,
          'observed_improvements': assessment,
          'round_type': roundType,
          'subjective': subjective,
          'objective': objective,
          'assessment': assessment,
          'plan': planText,
          'vitals_snapshot': vitalsSnapshot,
          'round_date': (roundDate ?? DateTime.now()).toIso8601String(),
        });
        await _loadAllData();
      },
    );
  }

  Widget _buildNonIcuNotice() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blueGrey.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.monitor_heart_outlined, color: Colors.blueGrey.shade300, size: 48),
            ),
            const SizedBox(height: 16),
            const Text(
              'ICU Monitoring Inactive',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                fontFamily: AppTheme.fontFamily,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This patient is currently admitted to a ${widget.admission['ward_type'] ?? 'regular'} bed. ICU Telemetry and active alert logging are only available for patients admitted to ICU beds.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.grey,
                fontFamily: AppTheme.fontFamily,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBedsideMonitor(Map<String, dynamic>? latestVitals) {
    final bool hasData = latestVitals != null;
    
    final pulseVal = hasData ? latestVitals['pulse']?.toString() ?? '--' : '--';
    final spo2Val = hasData ? latestVitals['spo2']?.toString() ?? '--' : '--';
    final sysVal = hasData ? latestVitals['blood_pressure_systolic']?.toString() ?? '--' : '--';
    final diaVal = hasData ? latestVitals['blood_pressure_diastolic']?.toString() ?? '--' : '--';
    final tempVal = hasData ? latestVitals['temperature']?.toString() ?? '--' : '--';
    
    final pulseAbnormal = hasData && latestVitals['pulse'] != null && _isVitalAbnormal('PULSE', latestVitals['pulse']);
    final spo2Abnormal = hasData && latestVitals['spo2'] != null && _isVitalAbnormal('SPO2', latestVitals['spo2']);
    final bpAbnormal = hasData && latestVitals['blood_pressure_systolic'] != null && _isVitalAbnormal('BP_SYS', latestVitals['blood_pressure_systolic']);
    final tempAbnormal = hasData && latestVitals['temperature'] != null && _isVitalAbnormal('TEMP', latestVitals['temperature']);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: Colors.blueGrey.shade800, width: 1.5),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          (() {
            final bool isMobile = MediaQuery.of(context).size.width < 900;
            return isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.monitor_heart, color: Colors.greenAccent, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'ICU BEDSIDE MONITOR - BED ${widget.admission['bed_number'] ?? 'ICU'}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _PulseDot(active: hasData && !pulseAbnormal, alert: pulseAbnormal),
                          const SizedBox(width: 6),
                          Text(
                            hasData ? 'TELEMETRY LIVE' : 'MONITOR STANDBY',
                            style: TextStyle(
                              color: hasData 
                                ? (pulseAbnormal || spo2Abnormal ? Colors.redAccent : Colors.greenAccent) 
                                : Colors.amberAccent,
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            const Icon(Icons.monitor_heart, color: Colors.greenAccent, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'ICU BEDSIDE MONITOR - BED ${widget.admission['bed_number'] ?? 'ICU'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        children: [
                          _PulseDot(active: hasData && !pulseAbnormal, alert: pulseAbnormal),
                          const SizedBox(width: 6),
                          Text(
                            hasData ? 'TELEMETRY LIVE' : 'MONITOR STANDBY',
                            style: TextStyle(
                              color: hasData 
                                ? (pulseAbnormal || spo2Abnormal ? Colors.redAccent : Colors.greenAccent) 
                                : Colors.amberAccent,
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
          })(),
          const SizedBox(height: 20),
          GridView.count(
            crossAxisCount: MediaQuery.of(context).size.width < 800 ? 2 : 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 1.4,
            children: [
              _buildTelemetryCell(
                title: 'PULSE / HR',
                value: pulseVal,
                unit: 'bpm',
                icon: Icons.favorite,
                color: const Color(0xFF10B981),
                isAbnormal: pulseAbnormal,
                hasData: pulseVal != '--',
              ),
              _buildTelemetryCell(
                title: 'SPO2',
                value: spo2Val,
                unit: '%',
                icon: Icons.opacity,
                color: const Color(0xFF06B6D4),
                isAbnormal: spo2Abnormal,
                hasData: spo2Val != '--',
              ),
              _buildTelemetryCell(
                title: 'BLOOD PRESSURE',
                value: hasData && sysVal != '--' ? '$sysVal/$diaVal' : '--',
                unit: 'mmHg',
                icon: Icons.bloodtype,
                color: const Color(0xFFF59E0B),
                isAbnormal: bpAbnormal,
                hasData: sysVal != '--',
              ),
              _buildTelemetryCell(
                title: 'TEMPERATURE',
                value: tempVal,
                unit: '°F',
                icon: Icons.thermostat,
                color: const Color(0xFFEC4899),
                isAbnormal: tempAbnormal,
                hasData: tempVal != '--',
              ),
            ],
          ),
          if (!hasData) ...[
            const SizedBox(height: 16),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade900.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade800.withOpacity(0.5)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.amberAccent.shade200, size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'No vitals telemetry streamed. Use the simulator below to log baseline vitals.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontFamily: AppTheme.fontFamily,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 16),
            (() {
              final bool isMobile = MediaQuery.of(context).size.width < 900;
              return isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Last Streamed: ${_safeFormatDate(latestVitals['created_at'])}',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 11,
                            fontFamily: AppTheme.fontFamily,
                          ),
                        ),
                        if (pulseAbnormal || spo2Abnormal || bpAbnormal || tempAbnormal) ...[
                          const SizedBox(height: 6),
                          const _BlinkingAlertText(),
                        ],
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Last Streamed: ${_safeFormatDate(latestVitals['created_at'])}',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 11,
                            fontFamily: AppTheme.fontFamily,
                          ),
                        ),
                        if (pulseAbnormal || spo2Abnormal || bpAbnormal || tempAbnormal)
                          const _BlinkingAlertText(),
                      ],
                    );
            })(),
          ],
        ],
      ),
    );
  }

  Widget _buildTelemetryCell({
    required String title,
    required String value,
    required String unit,
    required IconData icon,
    required Color color,
    required bool isAbnormal,
    required bool hasData,
  }) {
    final displayColor = isAbnormal ? Colors.redAccent : color;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isAbnormal ? Colors.redAccent.withOpacity(0.8) : Colors.blueGrey.shade800,
          width: isAbnormal ? 1.5 : 1,
        ),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    fontFamily: AppTheme.fontFamily,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                icon,
                color: displayColor.withOpacity(0.7),
                size: 16,
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  value,
                  style: TextStyle(
                    color: displayColor,
                    fontSize: value.length > 5 ? 16 : 24,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'Courier',
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: TextStyle(
                  color: Colors.grey.shade500,
                  fontSize: 10,
                  fontFamily: AppTheme.fontFamily,
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isAbnormal 
                  ? Colors.red.withOpacity(0.2) 
                  : (hasData ? color.withOpacity(0.1) : Colors.grey.withOpacity(0.1)),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              isAbnormal ? 'CRITICAL' : (hasData ? 'NORMAL' : 'STANDBY'),
              style: TextStyle(
                color: isAbnormal ? Colors.redAccent : (hasData ? color : Colors.grey.shade500),
                fontSize: 8,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimulationPanel() {
    return Card(
      elevation: 0,
      color: Colors.blueGrey.shade50.withOpacity(0.4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.blueGrey.shade100),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.tune, color: AppTheme.primaryColor),
                const SizedBox(width: 8),
                const Text(
                  'ICU Telemetry Simulator',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    fontFamily: AppTheme.fontFamily,
                  ),
                ),
                if (_isSimulating) ...[
                  const SizedBox(width: 12),
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Verify the bedside monitor and critical ICU alert triggers on-the-fly using preset telemetry signs:',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey,
                fontFamily: AppTheme.fontFamily,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _buildSimButton(
                  label: 'Normal Vitals',
                  description: 'Pulse 72 | SPO2 98% | BP 120/80',
                  color: Colors.green,
                  onPressed: _isSimulating ? null : () => _simulateVitals(
                    spo2: 98,
                    systolic: 120,
                    diastolic: 80,
                    temp: 98.4,
                    pulse: 72,
                    respRate: 16,
                    description: 'Normal Vitals Preset',
                  ),
                ),
                _buildSimButton(
                  label: 'Critical SPO2 (Hypoxia)',
                  description: 'SPO2 88% (Threshold < 90%)',
                  color: Colors.red,
                  onPressed: _isSimulating ? null : () => _simulateVitals(
                    spo2: 88,
                    systolic: 110,
                    diastolic: 70,
                    temp: 98.6,
                    pulse: 85,
                    respRate: 22,
                    description: 'Critical SPO2 (Hypoxia)',
                  ),
                ),
                _buildSimButton(
                  label: 'Critical BP (Hypertension)',
                  description: 'BP Systolic 175 (Threshold > 170)',
                  color: Colors.orange,
                  onPressed: _isSimulating ? null : () => _simulateVitals(
                    spo2: 96,
                    systolic: 175,
                    diastolic: 95,
                    temp: 98.2,
                    pulse: 98,
                    respRate: 18,
                    description: 'Critical BP (Hypertension)',
                  ),
                ),
                _buildSimButton(
                  label: 'High Fever (Hyperpyrexia)',
                  description: 'Temp 103.0°F (Threshold > 102°F)',
                  color: Colors.pink,
                  onPressed: _isSimulating ? null : () => _simulateVitals(
                    spo2: 95,
                    systolic: 115,
                    diastolic: 75,
                    temp: 103.0,
                    pulse: 110,
                    respRate: 20,
                    description: 'High Fever (Hyperpyrexia)',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimButton({
    required String label,
    required String description,
    required Color color,
    required VoidCallback? onPressed,
  }) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 240),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3)),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      fontFamily: AppTheme.fontFamily,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              description,
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey.shade600,
                fontFamily: AppTheme.fontFamily,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDoctorIcuTab() {
    if (_admissionData['ward_type'] != 'ICU' && _icuAlerts.isEmpty) {
      return _buildNonIcuNotice();
    }

    final activeAlerts = _icuAlerts
        .where((a) => a['status'] != 'Resolved')
        .toList();
    final resolvedAlerts = _icuAlerts
        .where((a) => a['status'] == 'Resolved')
        .toList();

    final latestVitals = _vitalsHistory.isNotEmpty ? _vitalsHistory.first : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBedsideMonitor(latestVitals),
          if (_admissionData['ward_type'] == 'ICU') ...[
            const SizedBox(height: 20),
            _buildSimulationPanel(),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 20),
              const SizedBox(width: 8),
              Text(
                'Active & Acknowledged Alerts (${activeAlerts.length})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (activeAlerts.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 18),
                  SizedBox(width: 8),
                  Text('No active critical alerts. Patient condition is stable.', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                ],
              ),
            )
          else
            ...activeAlerts.map((a) => _buildAlertCard(a)),
          const Divider(height: 40),
          Row(
            children: [
              const Icon(Icons.history, color: Colors.green, size: 20),
              const SizedBox(width: 8),
              Text(
                'Resolved Alerts History (${resolvedAlerts.length})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (resolvedAlerts.isEmpty)
            const Text('No past resolved alerts for this admission.')
          else
            ...resolvedAlerts.map((a) => _buildAlertCard(a)),
        ],
      ),
    );
  }

  Widget _buildAlertCard(Map<String, dynamic> a) {
    final status = a['status']?.toString() ?? 'Active';
    final isActive = status == 'Active';
    final isAcknowledged = status == 'Acknowledged';
    final isResolved = status == 'Resolved';

    final alertType = a['alert_type'] ?? 'Critical Alert';
    final severity = a['severity'] ?? 'Critical';
    final isCritical = severity.toString().toLowerCase() == 'critical';
    final date = _safeFormatDate(a['created_at'], pattern: 'dd/MM/yyyy hh:mm a');
    final message = a['alert_message'] ?? 'Abnormal physiological parameter detected.';

    final patientName = widget.admission['patient_name'] ?? 'Admitted Patient';
    final patientId = widget.admission['patient_display_id'] ?? widget.admission['patient_id']?.toString() ?? '';
    final bedNum = widget.admission['bed_number'] ?? '--';
    final wardType = widget.admission['ward_type'] ?? 'General';

    // Parse action history
    List<dynamic> historyList = [];
    try {
      if (a['action_history'] is List) {
        historyList = a['action_history'] as List;
      } else if (a['action_history'] is String && a['action_history'].toString().trim().isNotEmpty) {
        historyList = jsonDecode(a['action_history']) as List;
      }
    } catch (_) {}

    Color cardBg = Colors.grey.shade50;
    Color borderColor = Colors.grey.shade300;
    Color statusBg = Colors.grey.shade100;
    Color statusColor = Colors.grey.shade800;

    if (isActive) {
      cardBg = isCritical ? const Color(0xFFFEF2F2) : const Color(0xFFFFFBEB);
      borderColor = isCritical ? const Color(0xFFFCA5A5) : const Color(0xFFFCD34D);
      statusBg = isCritical ? const Color(0xFFFEE2E2) : const Color(0xFFFEF3C7);
      statusColor = isCritical ? const Color(0xFFDC2626) : const Color(0xFFD97706);
    } else if (isAcknowledged) {
      cardBg = const Color(0xFFEFF6FF);
      borderColor = const Color(0xFF93C5FD);
      statusBg = const Color(0xFFDBEAFE);
      statusColor = const Color(0xFF2563EB);
    } else if (isResolved) {
      cardBg = const Color(0xFFF0FDF4);
      borderColor = const Color(0xFF86EFAC);
      statusBg = const Color(0xFFDCFCE7);
      statusColor = const Color(0xFF16A34A);
    }

    return Card(
      elevation: 0,
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor, width: isActive ? 1.5 : 1),
      ),
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isCritical ? Colors.red.shade700 : Colors.amber.shade700,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 14, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        alertType,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isCritical ? Colors.red.shade100 : Colors.amber.shade100,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    severity,
                    style: TextStyle(
                      color: isCritical ? Colors.red.shade800 : Colors.amber.shade900,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: borderColor),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Patient: $patientName ${patientId.isNotEmpty ? "($patientId)" : ""} • $wardType Ward (Bed $bedNum)',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.black87),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: isCritical ? Colors.red.shade900 : Colors.black87,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Triggered: $date',
              style: const TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor),
            ),
            if (a['acknowledged_by'] != null && a['acknowledged_by'].toString().isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                'Acknowledged by: ${a['acknowledged_by']}${a['acknowledged_at'] != null ? " at ${_safeFormatDate(a['acknowledged_at'], pattern: 'dd/MM/yyyy hh:mm a')}" : ""}',
                style: TextStyle(fontSize: 11, color: Colors.blue.shade800, fontWeight: FontWeight.w500),
              ),
            ],
            if (a['resolved_by'] != null && a['resolved_by'].toString().isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                'Resolved by: ${a['resolved_by']}${a['resolved_at'] != null ? " at ${_safeFormatDate(a['resolved_at'], pattern: 'dd/MM/yyyy hh:mm a')}" : ""}',
                style: TextStyle(fontSize: 11, color: Colors.green.shade800, fontWeight: FontWeight.w500),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                if (isActive) ...[
                  ElevatedButton.icon(
                    onPressed: () => _acknowledgeAlert(a['id']),
                    icon: const Icon(Icons.thumb_up_alt_outlined, size: 14, color: Colors.white),
                    label: const Text('Acknowledge', style: TextStyle(color: Colors.white, fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => _resolveAlert(a['id']),
                    icon: const Icon(Icons.check_circle_outline, size: 14, color: Colors.white),
                    label: const Text('Resolve', style: TextStyle(color: Colors.white, fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ] else if (isAcknowledged) ...[
                  ElevatedButton.icon(
                    onPressed: () => _resolveAlert(a['id']),
                    icon: const Icon(Icons.check_circle_outline, size: 14, color: Colors.white),
                    label: const Text('Resolve Alert', style: TextStyle(color: Colors.white, fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
                const Spacer(),
                if (historyList.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => _showAlertHistoryDialog(a, historyList),
                    icon: const Icon(Icons.history, size: 15, color: AppTheme.primaryColor),
                    label: Text(
                      'Action History (${historyList.length})',
                      style: const TextStyle(color: AppTheme.primaryColor, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAlertHistoryDialog(Map<String, dynamic> a, List<dynamic> historyList) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.history, color: AppTheme.primaryColor),
            const SizedBox(width: 8),
            Text('${a['alert_type'] ?? 'Critical Alert'} - Action History', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Condition: ${a['alert_message']}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('Patient: ${widget.admission['patient_name']} • Bed ${widget.admission['bed_number']} (${widget.admission['ward_type']})', style: const TextStyle(fontSize: 12, color: Colors.grey)),
              const Divider(height: 24),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: historyList.length,
                  itemBuilder: (context, idx) {
                    final h = historyList[idx];
                    final action = h['action'] ?? 'Update';
                    final by = h['by'] ?? 'System';
                    final at = _safeFormatDate(h['at'], pattern: 'dd/MM/yyyy hh:mm a');
                    final notes = h['notes'] ?? '';

                    Color actionColor = Colors.grey;
                    if (action == 'Triggered') actionColor = Colors.red;
                    if (action == 'Acknowledged') actionColor = Colors.blue;
                    if (action == 'Resolved') actionColor = Colors.green;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(color: actionColor.withOpacity(0.1), shape: BoxShape.circle),
                            child: Icon(Icons.circle, size: 8, color: actionColor),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(action, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: actionColor)),
                                    const SizedBox(width: 6),
                                    Text('by $by', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                                if (notes.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(notes, style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                                ],
                                const SizedBox(height: 2),
                                Text(at, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  Widget _buildDoctorDischargeTab() {
    final bool isMobile = MediaQuery.of(context).size.width < 900;
    final isAlreadyDischarged = _admissionData['status'] == 'Discharged' ||
        (_admissionData['discharge_summary'] != null &&
            _admissionData['discharge_summary'].toString().isNotEmpty);

    return IpdAutomatedDischargeSummaryWidget(
      admission: _admissionData,
      isMobile: isMobile,
      isAlreadyDischarged: isAlreadyDischarged,
      onFetchDischargeData: () async {
        return await _ipdController.fetchDischargeSummaryData(_admissionId ?? _admissionData['id']);
      },
      onFinalizeDischarge: ({
        required String finalDiagnosis,
        required String treatmentSummary,
        required String medicationPlan,
        String? dischargeInstructions,
        String? followUpDate,
      }) async {
        await _ipdController.dischargePatient(
          _admissionId ?? _admissionData['id'],
          '',
          finalDiagnosis: finalDiagnosis,
          treatmentSummary: treatmentSummary,
          medicationPlan: medicationPlan,
          dischargeInstructions: dischargeInstructions,
          followUpDate: followUpDate,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Patient discharge finalized and summary generated!'),
              backgroundColor: Colors.green,
            ),
          );
          _goBack();
        }
      },
    );
  }

  // --- NURSE TABS ---

  Widget _buildNurseVitalsEntryTab() {
    final bool isMobile = MediaQuery.of(context).size.width < 900;

    final Widget formCard = Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Form(
          key: _vitalsFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.monitor_heart,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Log Daily Vitals',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Record patient vital measurements',
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Systolic & Diastolic BP
              Row(
                children: [
                  Expanded(
                    child: _buildVitalsField(
                      controller: _bpSystolicController,
                      label: 'Systolic BP',
                      hint: 'Systolic',
                      suffix: 'mmHg',
                      icon: Icons.favorite_outline,
                      maxLength: 3,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                  SizedBox(width: isMobile ? 12 : 20),
                  Expanded(
                    child: _buildVitalsField(
                      controller: _bpDiastolicController,
                      label: 'Diastolic BP',
                      hint: 'Diastolic',
                      suffix: 'mmHg',
                      icon: Icons.favorite_outline,
                      maxLength: 3,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Temperature & Pulse
              Row(
                children: [
                  Expanded(
                    child: _buildVitalsField(
                      controller: _tempController,
                      label: 'Temperature',
                      hint: 'Enter Temp',
                      suffix: '°F',
                      icon: Icons.thermostat,
                      maxLength: 5,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                    ),
                  ),
                  SizedBox(width: isMobile ? 12 : 20),
                  Expanded(
                    child: _buildVitalsField(
                      controller: _pulseController,
                      label: 'Pulse',
                      hint: 'Enter Pulse',
                      suffix: 'bpm',
                      icon: Icons.monitor_heart_outlined,
                      maxLength: 3,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // SPO2 & Respiratory Rate
              Row(
                children: [
                  Expanded(
                    child: _buildVitalsField(
                      controller: _spo2Controller,
                      label: 'SPO2',
                      hint: 'Enter SPO2',
                      suffix: '%',
                      icon: Icons.air,
                      maxLength: 3,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                  SizedBox(width: isMobile ? 12 : 20),
                  Expanded(
                    child: _buildVitalsField(
                      controller: _respRateController,
                      label: 'Resp Rate',
                      hint: 'Enter Resp Rate',
                      suffix: 'bpm',
                      icon: Icons.water_drop_outlined,
                      maxLength: 3,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isSubmittingVitals ? null : _submitVitals,
                  icon: _isSubmittingVitals
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save),
                  label: Text(
                    _isSubmittingVitals ? 'Recording Vitals...' : 'Record Vitals',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final Widget historyCard = Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.history,
                    color: AppTheme.primaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vitals Log History',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'History of logged vitals',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildVitalsHistoryList(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 1300),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // On mobile, render the Log Daily Vitals Form first for immediate access
                    formCard,
                    const SizedBox(height: 16),
                    // Clinical Graphical TPR Progression below form
                    TprChartsWidget(
                      vitals: _vitalsHistory,
                      isMobile: isMobile,
                    ),
                    const SizedBox(height: 16),
                    historyCard,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Clinical Graphical TPR Progression
                    TprChartsWidget(
                      vitals: _vitalsHistory,
                      isMobile: isMobile,
                    ),
                    const SizedBox(height: 24),

                    // Vitals Entry Form & History Card
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: formCard),
                        const SizedBox(width: 24),
                        Expanded(flex: 2, child: historyCard),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildVitalsField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required String suffix,
    required IconData icon,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
    TextInputType keyboardType = TextInputType.number,
  }) {
    final String labelWithStar = '$label *';
    final bool hasStar = labelWithStar.endsWith(' *');
    final String baseText = hasStar
        ? labelWithStar.substring(0, labelWithStar.length - 2)
        : labelWithStar;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10.0),
          child: RichText(
            text: TextSpan(
              text: baseText,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.black,
                fontFamily: 'Inter',
              ),
              children: [
                if (hasStar)
                  const TextSpan(
                    text: ' *',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ),
        ),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          inputFormatters: inputFormatters,
          maxLength: maxLength,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFFCBD5E0), fontSize: 13),
            suffixText: suffix,
            counterText: maxLength != null ? '' : null,
            suffixStyle: const TextStyle(
              color: Color(0xFF718096),
              fontSize: 13,
            ),
            prefixIcon: Icon(icon, size: 18, color: AppTheme.primaryColor),
            filled: true,
            fillColor: AppTheme.backgroundColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                color: AppTheme.primaryColor,
                width: 1,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please enter $label';
            }
            final text = value.trim();
            if (label == 'Systolic BP') {
              final num = int.tryParse(text);
              if (num == null) return 'Must be integer';
              if (num == 0) return 'Cannot be 0';
              if (num < 90 || num > 300) return 'Must be 90 to 300';
            } else if (label == 'Diastolic BP') {
              final num = int.tryParse(text);
              if (num == null) return 'Must be integer';
              if (num == 0) return 'Cannot be 0';
              if (num < 50 || num > 180) return 'Must be 50 to 180';
            } else if (label == 'Temperature') {
              final num = double.tryParse(text);
              if (num == null) return 'Must be number';
              if (num == 0) return 'Cannot be 0';
              if (num < 90 || num > 115) return 'Must be 90 to 115';
            } else if (label == 'Pulse') {
              final num = int.tryParse(text);
              if (num == null) return 'Must be integer';
              if (num == 0) return 'Cannot be 0';
              if (num < 30 || num > 250) return 'Must be 30 to 250';
            } else if (label == 'SPO2') {
              final num = int.tryParse(text);
              if (num == null) return 'Must be integer';
              if (num == 0) return 'Cannot be 0';
              if (num < 50 || num > 100) return 'Must be 50 to 100';
            } else if (label == 'Respiratory Rate') {
              final num = int.tryParse(text);
              if (num == null) return 'Must be integer';
              if (num == 0) return 'Cannot be 0';
              if (num < 8 || num > 60) return 'Must be 8 to 60';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildNurseMedAdminTab() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.of(context).size.width < 900 ? 16 : 24),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 1300),
          child: IpdMarWidget(
            admission: _admissionData,
            prescriptions: _prescriptions,
            medicationLogs: _medicationLogs,
            currentNurseName: _staffName,
            isMobile: MediaQuery.of(context).size.width < 900,
            onRefresh: _loadAllData,
            onAdministerDose: ({
              required int prescriptionId,
              required String status,
              required String remarks,
              String? administeredAt,
            }) async {
              await _submitMedicationLog(
                prescriptionId: prescriptionId,
                status: status,
                remarks: remarks,
                administeredAt: administeredAt,
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildNursePrescriptionCard(Map<String, dynamic> p) {
    final String name = p['medicine_name'] ?? '--';
    final String dosage = p['dosage'] ?? '--';
    final String frequency = p['frequency'] ?? '--';
    final String route = p['route'] ?? '--';
    final String duration = p['duration'] ?? '--';
    final String instructions = p['instructions'] ?? '';

    final int prescriptionId = p['id'];
    final bool isAlreadyGiven = _medicationLogs.any((log) {
      if (log['prescription_id'] != prescriptionId) return false;
      if (log['status'] != 'Given') return false;
      try {
        final loggedAt = DateTime.parse(
          log['administered_at'] ?? log['created_at'],
        ).toLocal();
        return DateTime.now().difference(loggedAt).inHours < 8;
      } catch (_) {
        return true;
      }
    });

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.01),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.medication,
                  color: AppTheme.primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$dosage • $frequency',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: isAlreadyGiven
                      ? Colors.green.shade50
                      : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isAlreadyGiven ? 'Given' : 'Active',
                  style: TextStyle(
                    color: isAlreadyGiven ? Colors.green : Colors.blue,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildPrescriptionChip('Route', route, Icons.route_outlined),
              _buildPrescriptionChip(
                'Duration',
                duration,
                Icons.calendar_today_outlined,
              ),
            ],
          ),
          if (instructions.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Text(
                instructions,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade800,
                  height: 1.4,
                ),
              ),
            ),
          ],
          if (!isAlreadyGiven) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showMedicationDeviationDialog(p),
                    icon: const Icon(
                      Icons.warning_amber_rounded,
                      size: 16,
                      color: Colors.orange,
                    ),
                    label: const Text(
                      'Miss/Delay',
                      style: TextStyle(color: Colors.orange, fontSize: 13),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.orange),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _submitMedicationLog(
                      prescriptionId: p['id'],
                      status: 'Given',
                      remarks: '',
                    ),
                    icon: const Icon(
                      Icons.check_circle_outline,
                      size: 16,
                      color: Colors.white,
                    ),
                    label: const Text(
                      'Give Dose',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNurseNotesTab() {
    final bool isMobile = MediaQuery.of(context).size.width < 900;

    final Widget leftCard = Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _progFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.note_alt_outlined,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Record Nursing Log',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Add nursing observations and patient notes',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 30),

              // BP FIELD
              _buildNursingField(
                controller: _bpSystolicController,
                label: 'Blood Pressure',
                hint: '120/80',
                icon: Icons.favorite_outline,
                maxLength: 7,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9/]')),
                ],
                keyboardType: TextInputType.text,
                validator: (val) {
                  final text = val?.trim() ?? '';
                  if (text.isEmpty) return null;
                  if (!text.contains('/')) {
                    final num = int.tryParse(text);
                    if (num == null) return 'BP must be systolic/diastolic (e.g. 120/80)';
                    if (num == 0) return 'Cannot be 0';
                    if (num < 90 || num > 300) return 'Systolic must be 90 to 300';
                    return null;
                  }
                  final parts = text.split('/');
                  final sys = int.tryParse(parts[0].trim());
                  final dia = int.tryParse(parts[1].trim());
                  if (sys == null || dia == null) return 'Invalid numbers';
                  if (sys == 0 || dia == 0) return 'Cannot be 0';
                  if (sys < 90 || sys > 300) return 'Systolic must be 90 to 300';
                  if (dia < 50 || dia > 180) return 'Diastolic must be 50 to 180';
                  return null;
                },
              ),

              const SizedBox(height: 20),

              // TEMP & PULSE
              isMobile
                  ? Column(
                      children: [
                        _buildNursingField(
                          controller: _tempController,
                          label: 'Temperature',
                          hint: '98.6 °F',
                          icon: Icons.thermostat_outlined,
                          maxLength: 5,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                          ],
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          validator: (val) {
                            final text = val?.trim() ?? '';
                            if (text.isEmpty) return null;
                            final num = double.tryParse(text);
                            if (num == null) return 'Must be number';
                            if (num == 0) return 'Cannot be 0';
                            if (num < 90 || num > 115) return 'Must be 90 to 115';
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        _buildNursingField(
                          controller: _pulseController,
                          label: 'Pulse',
                          hint: '72 bpm',
                          icon: Icons.monitor_heart_outlined,
                          maxLength: 3,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          keyboardType: TextInputType.number,
                          validator: (val) {
                            final text = val?.trim() ?? '';
                            if (text.isEmpty) return null;
                            final num = int.tryParse(text);
                            if (num == null) return 'Must be integer';
                            if (num == 0) return 'Cannot be 0';
                            if (num < 30 || num > 250) return 'Must be 30 to 250';
                            return null;
                          },
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: _buildNursingField(
                            controller: _tempController,
                            label: 'Temperature',
                            hint: '98.6 °F',
                            icon: Icons.thermostat_outlined,
                            maxLength: 5,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                            ],
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (val) {
                              final text = val?.trim() ?? '';
                              if (text.isEmpty) return null;
                              final num = double.tryParse(text);
                              if (num == null) return 'Must be number';
                              if (num == 0) return 'Cannot be 0';
                              if (num < 90 || num > 115) return 'Must be 90 to 115';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: _buildNursingField(
                            controller: _pulseController,
                            label: 'Pulse',
                            hint: '72 bpm',
                            icon: Icons.monitor_heart_outlined,
                            maxLength: 3,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            keyboardType: TextInputType.number,
                            validator: (val) {
                              final text = val?.trim() ?? '';
                              if (text.isEmpty) return null;
                              final num = int.tryParse(text);
                              if (num == null) return 'Must be integer';
                              if (num == 0) return 'Cannot be 0';
                              if (num < 30 || num > 250) return 'Must be 30 to 250';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),

              const SizedBox(height: 20),

              // SUGAR LEVEL
              _buildNursingField(
                controller: _spo2Controller,
                label: 'Sugar Level',
                hint: '98 mg/dL',
                icon: Icons.water_drop_outlined,
                maxLength: 6,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (val) {
                  final text = val?.trim() ?? '';
                  if (text.isEmpty) return null;
                  final num = double.tryParse(text);
                  if (num == null) return 'Must be number';
                  if (num == 0) return 'Cannot be 0';
                  if (num < 30 || num > 600) return 'Must be 30 to 600';
                  return null;
                },
              ),

              const SizedBox(height: 24),

              // NURSING NOTES
              const Text(
                'Nursing Notes *',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 8),

              TextFormField(
                controller: _noteController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText:
                      'Enter nursing notes (e.g. Patient reports mild pain)...',
                  alignLabelWithHint: true,
                  prefixIcon: const Padding(
                    padding: EdgeInsets.only(bottom: 50),
                    child: Icon(
                      Icons.note_alt_outlined,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: AppTheme.primaryColor,
                      width: 1.5,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // OBSERVATION
              const Text(
                'Observation',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 8),

              TextFormField(
                controller: _obsController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText:
                      'Enter observations (e.g. Patient conscious and stable)...',
                  alignLabelWithHint: true,
                  prefixIcon: const Padding(
                    padding: EdgeInsets.only(bottom: 50),
                    child: Icon(
                      Icons.visibility_outlined,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: AppTheme.primaryColor,
                      width: 1.5,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 30),

              // BUTTON
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _submitProgressNote,
                  icon: const Icon(Icons.save),
                  label: const Text(
                    'Save Nursing Note',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final Widget rightCard = Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.history, color: Colors.green),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nursing Log History',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Previously recorded nursing observations',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            if (_progressNotes.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 70),
                child: Column(
                  children: [
                    Icon(
                      Icons.note_alt_outlined,
                      size: 70,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No nursing notes recorded',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              ..._progressNotes.map((note) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 18),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // TOP HEADER
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: AppTheme.primaryColor
                                .withOpacity(0.1),
                            child: const Icon(
                              Icons.person,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                          const SizedBox(width: 12),

                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Recorded by Nurse',
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  note['doctor_name'] ?? 'Duty Nurse',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          Text(
                            note['created_at'] != null
                                ? DateFormat(
                                    'dd/MM/yyyy hh:mm a',
                                  ).format(
                                    DateTime.parse(
                                      note['created_at'],
                                    ).toLocal(),
                                  )
                                : '--',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      // VITALS ROW
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _buildMiniVitalChip(
                            'BP',
                            _resolveVitalFromNote(note, 'blood_pressure', ['blood_pressure', 'bp'], regexPattern: r'BP:?\s*([\d/]+)'),
                            Icons.favorite_outline,
                          ),
                          _buildMiniVitalChip(
                            'Temp',
                            _resolveVitalFromNote(note, 'temperature', ['temperature', 'temp'], regexPattern: r'Temp(?:erature)?:?\s*([\d.]+)'),
                            Icons.thermostat_outlined,
                          ),
                          _buildMiniVitalChip(
                            'Pulse',
                            _resolveVitalFromNote(note, 'pulse', ['pulse', 'hr'], regexPattern: r'Pulse:?\s*(\d+)'),
                            Icons.monitor_heart_outlined,
                          ),
                          _buildMiniVitalChip(
                            'Sugar',
                            _resolveVitalFromNote(note, 'sugar_level', ['sugar_level', 'sugar', 'glucose', 'spo2'], regexPattern: r'Sugar:?\s*(\d+)'),
                            Icons.water_drop_outlined,
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.grey.shade200,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (note['notes'] != null &&
                                note['notes'].toString().trim().isNotEmpty) ...[
                              Row(
                                children: [
                                  const Icon(Icons.note_alt_outlined,
                                      size: 15, color: AppTheme.primaryColor),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Nursing Notes:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: Colors.grey.shade800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                note['notes'].toString(),
                                style: const TextStyle(fontSize: 14, height: 1.5),
                              ),
                              if (note['observation'] != null &&
                                  note['observation'].toString().trim().isNotEmpty &&
                                  note['observation'] != note['notes'])
                                const Divider(height: 18),
                            ],
                            if (note['observation'] != null &&
                                note['observation'].toString().trim().isNotEmpty &&
                                note['observation'] != note['notes']) ...[
                              Row(
                                children: [
                                  const Icon(Icons.visibility_outlined,
                                      size: 15, color: Color(0xFF0F5A8E)),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Observation:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: Colors.grey.shade800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                note['observation'].toString(),
                                style: const TextStyle(fontSize: 14, height: 1.5),
                              ),
                            ],
                            if ((note['notes'] == null ||
                                    note['notes'].toString().trim().isEmpty) &&
                                (note['observation'] == null ||
                                    note['observation'].toString().trim().isEmpty))
                              Text(
                                'No observations or notes added',
                                style: TextStyle(
                                    color: Colors.grey.shade600, fontSize: 13),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                leftCard,
                const SizedBox(height: 24),
                rightCard,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: leftCard),
                const SizedBox(width: 24),
                Expanded(flex: 6, child: rightCard),
              ],
            ),
    );
  }

  Widget _buildNursingField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          maxLength: maxLength,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: AppTheme.primaryColor, size: 18),
            filled: true,
            fillColor: Colors.grey.shade50,
            counterText: '',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppTheme.primaryColor,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _resolveVitalFromNote(
    Map<String, dynamic> note,
    String fieldKey,
    List<String> snapshotKeys, {
    String? regexPattern,
  }) {
    final direct = note[fieldKey]?.toString().trim();
    if (direct != null && direct.isNotEmpty && direct != '--' && direct != 'null') {
      return direct;
    }
    final snap = note['vitals_snapshot'];
    if (snap != null) {
      Map<String, dynamic>? snapMap;
      if (snap is Map) {
        snapMap = Map<String, dynamic>.from(snap);
      } else if (snap is String && snap.isNotEmpty) {
        try {
          snapMap = Map<String, dynamic>.from(jsonDecode(snap));
        } catch (_) {}
      }
      if (snapMap != null) {
        for (final k in snapshotKeys) {
          final v = snapMap[k]?.toString().trim();
          if (v != null && v.isNotEmpty && v != '--' && v != 'null') {
            return v;
          }
        }
      }
    }
    if (regexPattern != null) {
      final text = '${note['notes'] ?? ''} ${note['observation'] ?? ''}';
      final match = RegExp(regexPattern, caseSensitive: false).firstMatch(text);
      if (match != null && match.groupCount >= 1) {
        return match.group(1)!.trim();
      }
    }
    return '--';
  }

  Widget _buildMiniVitalChip(String title, String value, IconData icon) {
    String displayVal = value.trim();
    if (displayVal.isNotEmpty && displayVal != '--') {
      if (title == 'BP' && !displayVal.toLowerCase().contains('mmhg')) {
        displayVal = '$displayVal mmHg';
      } else if (title == 'Temp' && !displayVal.contains('°')) {
        displayVal = '$displayVal °F';
      } else if (title == 'Pulse' && !displayVal.toLowerCase().contains('bpm')) {
        displayVal = '$displayVal bpm';
      } else if (title == 'Sugar' && !displayVal.toLowerCase().contains('mg')) {
        displayVal = '$displayVal mg/dL';
      }
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppTheme.primaryColor),
          const SizedBox(width: 6),
          Text(
            '$title: $displayVal',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildNurseLabTab() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Lab Coordination Panel',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Update statuses of ordered lab tests for this patient.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _labOrders.isEmpty
                ? const Center(child: Text('No lab tests ordered.'))
                : ListView.builder(
                    itemCount: _labOrders.length,
                    itemBuilder: (context, index) {
                      final o = _labOrders[index];

                      return Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: Colors.grey.shade200),
                        ),
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          o['test_name'],
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Ordered by: Dr. ${o['doctor_name'] ?? '--'}',
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Column(
                                    children: [
                                      _buildStatusBadge(o['status']),
                                      const SizedBox(height: 8),
                                      if (o['status'] == 'Pending')
                                        ElevatedButton(
                                          onPressed: () => _updateLabStatus(
                                            o['id'],
                                            'Sample Collected',
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.blue,
                                            fixedSize: const Size(140, 36),
                                          ),
                                          child: const Text(
                                            'Collect Sample',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.white,
                                            ),
                                          ),
                                        )
                                      else if (o['status'] ==
                                          'Sample Collected')
                                        ElevatedButton(
                                          onPressed: () => _updateLabStatus(
                                            o['id'],
                                            'Sent to Lab',
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.orange,
                                            fixedSize: const Size(140, 36),
                                          ),
                                          child: const Text(
                                            'Send to Lab',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.white,
                                            ),
                                          ),
                                        )
                                      else if (o['status'] == 'Sent to Lab')
                                        ElevatedButton(
                                          onPressed: () {
                                            final notesCont =
                                                TextEditingController();
                                            showDialog(
                                              context: context,
                                              builder: (ctx) {
                                                bool isDirty() => notesCont.text.trim().isNotEmpty;
                                                return PopScope(
                                                  canPop: false,
                                                  onPopInvokedWithResult: (didPop, result) {
                                                    if (didPop) return;
                                                    DiscardDialogHelper.handleCancelOrDismiss(ctx, isDirty: isDirty());
                                                  },
                                                  child: AlertDialog(
                                                    title: const Text(
                                                      'Enter Lab Results',
                                                    ),
                                                    content: TextField(
                                                      controller: notesCont,
                                                      maxLines: 3,
                                                      decoration: const InputDecoration(
                                                        hintText:
                                                            'Enter test results...',
                                                      ),
                                                    ),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () =>
                                                            DiscardDialogHelper.handleCancelOrDismiss(ctx, isDirty: isDirty()),
                                                        child: const Text('Cancel'),
                                                      ),
                                                      ElevatedButton(
                                                        onPressed: () async {
                                                          Navigator.pop(ctx);
                                                          try {
                                                            await _ipdController
                                                                .updateLabOrderStatus(
                                                                  o['id'],
                                                                  {
                                                                    'status':
                                                                        'Completed',
                                                                    'result_notes':
                                                                        notesCont
                                                                            .text
                                                                            .trim(),
                                                                  },
                                                                );
                                                            _loadAllData();
                                                          } catch (e) {
                                                            ScaffoldMessenger.of(
                                                              context,
                                                            ).showSnackBar(
                                                              SnackBar(
                                                                content: Text(
                                                                  'Error: ',
                                                                ),
                                                              ),
                                                            );
                                                          }
                                                        },
                                                        child: const Text('Submit'),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              },
                                            );
                                          },
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.green,
                                            fixedSize: const Size(140, 36),
                                          ),
                                          child: const Text(
                                            'Complete Test',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                              if (o['status'] == 'Completed') ...[
                                const SizedBox(height: 14),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: Colors.grey.shade200,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: const [
                                          Icon(
                                            Icons.description_outlined,
                                            size: 14,
                                            color: AppTheme.primaryColor,
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            'Lab Results / Notes',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        (o['result_notes'] ?? '')
                                                .toString()
                                                .isNotEmpty
                                            ? o['result_notes']
                                            : 'No result notes entered.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade800,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildNurseIcuTab() {
    return _buildDoctorIcuTab();
  }

  // --- REUSABLE BADGES & WIDGETS ---

  Widget _buildStatusBadge(String status) {
    Color bg = Colors.grey;
    if (status == 'Pending') bg = Colors.orange;
    if (status == 'Sample Collected') bg = Colors.blue;
    if (status == 'Sent to Lab') bg = Colors.indigo;
    if (status == 'Completed') bg = Colors.green;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _buildEmptyState(String text, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(text, style: const TextStyle(color: Colors.grey, fontSize: 14)),
        ],
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  final bool active;
  final bool alert;
  const _PulseDot({Key? key, required this.active, required this.alert}) : super(key: key);

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.4, end: 1.0).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active && !widget.alert) {
      return Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: Colors.amber,
          shape: BoxShape.circle,
        ),
      );
    }
    
    final color = widget.alert ? Colors.redAccent : Colors.greenAccent;
    return FadeTransition(
      opacity: _animation,
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: color,
              blurRadius: 4,
              spreadRadius: 1,
            ),
          ],
        ),
      ),
    );
  }
}

class _BlinkingAlertText extends StatefulWidget {
  const _BlinkingAlertText({Key? key}) : super(key: key);

  @override
  State<_BlinkingAlertText> createState() => _BlinkingAlertTextState();
}

class _BlinkingAlertTextState extends State<_BlinkingAlertText> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.1, end: 1.0).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _animation,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.red.shade900,
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Text(
          '⚠️ TELEMETRY CRITICAL ALERT',
          style: TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}
