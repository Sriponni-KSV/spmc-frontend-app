import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../utils/app_theme.dart';
import '../utils/app_notification.dart';
import '../controllers/ipd_controller.dart';
import '../controllers/patient_controller.dart';
import '../controllers/admin_controller.dart';
import '../models/patient_model.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../widgets/custom_dropdown_search.dart';
import 'ipd_patient_detail_page.dart';
import '../controllers/nurse_shift_controller.dart';
import 'package:go_router/go_router.dart';
import '../core/routes/route_constants.dart';
import '../utils/app_localizations.dart';
import '../widgets/interactive_ward_bed_grid.dart';
import '../services/api_service.dart';
import '../utils/discard_dialog_helper.dart';

class IPDManagementScreen extends StatefulWidget {
  final bool isMobile;

  const IPDManagementScreen({Key? key, required this.isMobile})
    : super(key: key);

  @override
  State<IPDManagementScreen> createState() => _IPDManagementScreenState();
}

class _IPDManagementScreenState extends State<IPDManagementScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final IpdController _ipdController = IpdController();
  final PatientController _patientController = PatientController();
  final AdminController _adminController = AdminController();
  final NurseShiftController _nurseShiftController = NurseShiftController();

  List<Map<String, dynamic>> _handoversList = [];
  List<Map<String, dynamic>> _auditTrailList = [];

  List<Map<String, dynamic>> _beds = [];
  List<Map<String, dynamic>> _admissions = [];
  List<PatientModel> _patients = [];
  List<UserModel> _doctors = [];
  List<Map<String, dynamic>> _nurses = [];
  bool _isLoading = true;
  bool _isDoctor = false;
  bool _tabControllerReady = false;
  List<String> _assignedWards = [];
  List<Map<String, dynamic>> _allWardsShiftData = [];
  int _dischargeSummarySubTab = 0; // 0 = Active Inpatients, 1 = Discharged History
  List<Map<String, dynamic>> _activeIcuAlerts = [];
  final TextEditingController _admissionsSearchController = TextEditingController();
  String _admissionsSearchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  /// didChangeDependencies is the first place Provider.of(context) is safe.
  /// We read the role here ONCE and create the correctly-sized TabController.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final role =
        Provider.of<AuthProvider>(context).user?.role ?? '';
    _isDoctor = role == 'Doctor' || role == 'Anaesthetist';
    final isNurse = role == 'Nurse' || role == 'Head Nurse';
    int length = 3;
    if (_isDoctor) {
      length = 4;
    } else if (isNurse) {
      length = 5;
    }

    if (!_tabControllerReady) {
      _tabController = TabController(length: length, vsync: this);
      _tabControllerReady = true;
    } else if (_tabController.length != length) {
      _tabController.dispose();
      _tabController = TabController(length: length, vsync: this);
    }
  }

  @override
  void dispose() {
    _admissionsSearchController.dispose();
    if (_tabControllerReady) {
      _tabController.dispose();
    }
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    List<Map<String, dynamic>> bedsList = [];
    List<Map<String, dynamic>> admissionsList = [];
    List<PatientModel> patientsList = [];
    List<UserModel> doctorsList = [];
    List<Map<String, dynamic>> nursesList = [];
    List<Map<String, dynamic>> handovers = [];
    List<Map<String, dynamic>> auditLogs = [];
    String? errorMsg;

    try {
      bedsList = await _ipdController.fetchBeds();
    } catch (e) {
      errorMsg = e.toString();
    }
    try {
      admissionsList = await _ipdController.fetchAdmissions();
    } catch (e) {
      errorMsg ??= e.toString();
    }
    // Pending admissions are handled directly at the Admission Counter
    try {
      patientsList = await _patientController.fetchPatients();
    } catch (_) {}
    try {
      doctorsList = await _adminController.fetchStaff(role: 'Doctor');
    } catch (_) {}
    try {
      nursesList = await _ipdController.fetchNurses();
    } catch (_) {}

    final currentUser = Provider.of<AuthProvider>(context, listen: false).user;
    final role = currentUser?.role ?? '';
    List<Map<String, dynamic>> allWardsShiftData = [];
    List<String> assignedWardsList = [];

    if (role == 'Nurse') {
      try {
        final res = await _nurseShiftController.fetchActiveShift(nurseId: currentUser?.id);
        if (res['success'] == true && res['active'] == true) {
          final List data = res['data'] ?? [];
          allWardsShiftData = List<Map<String, dynamic>>.from(data);
          for (final w in allWardsShiftData) {
            if (w['assigned_nurse_id']?.toString() == currentUser?.id.toString()) {
              final wType = w['ward_type']?.toString();
              if (wType != null) {
                assignedWardsList.add(wType);
              }
            }
          }
        }
      } catch (_) {}

      try {
        handovers = await _nurseShiftController.fetchHandovers();
      } catch (_) {}
      try {
        final allLogs = await _nurseShiftController.fetchAuditTrail();
        if (currentUser != null) {
          auditLogs = allLogs.where((log) => log['nurse_id'] == currentUser.id).toList();
        } else {
          auditLogs = allLogs;
        }
      } catch (_) {}
    }

    List<Map<String, dynamic>> activeAlerts = [];
    try {
      final res = await ApiService.get('${_ipdController.baseUrl}/ipd/icu/dashboard');
      if (res.statusCode == 200) {
        final body = ApiService.decodeJsonResponse(res);
        if (body['success'] == true && body['data'] is List) {
          activeAlerts = List<Map<String, dynamic>>.from(body['data']);
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _beds = bedsList;
        _admissions = admissionsList;
        _patients = patientsList;
        _doctors = doctorsList;
        _nurses = nursesList;
        _handoversList = handovers;
        _auditTrailList = auditLogs;
        _allWardsShiftData = allWardsShiftData;
        _assignedWards = assignedWardsList;
        _activeIcuAlerts = activeAlerts;
        _isLoading = false;
      });
      if (errorMsg != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            content: Text(
              'Warning: $errorMsg',
              textAlign: TextAlign.center,
              softWrap: true,
              style: const TextStyle(color: Colors.white, fontSize: 13.5),
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  int get _admittedCount {
    final activePatients = <dynamic>{};
    for (final a in _admissions) {
      if (a['status'] == 'Admitted' &&
          a['discharge_date'] == null &&
          a['bed_number'] != null &&
          a['bed_number'].toString().trim().isNotEmpty) {
        activePatients.add(a['patient_id'] ?? a['id']);
      }
    }
    return activePatients.length;
  }
  int get _availableBedsCount =>
      _beds.where((b) => b['status'] == 'Available').length;
  int get _icuOccupancy => _admissions
      .where((a) => a['status'] == 'Admitted' && a['ward_type'] == 'ICU')
      .length;

  @override
  Widget build(BuildContext context) {
    final userRole =
        Provider.of<AuthProvider>(context).user?.role ??
        'Doctor';

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(userRole),
                if (_activeIcuAlerts.isNotEmpty) _buildCriticalIcuAlertBanner(),
                _buildStatsRow(userRole == 'Nurse'),
                _buildTabBar(_isDoctor),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildActiveAdmissionsTab(userRole),
                      _buildBedAvailabilityTab(userRole == 'Nurse'),
                      _buildDischargeHistoryTab(),
                      if (_isDoctor) _buildICUDashboardTab(),
                      if (userRole == 'Nurse') ...[
                        _buildShiftHandoversTab(),
                        _buildAuditTrailTab(),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildHeader(String userRole) {
    final headerTitle = context.tr('ipd_management', fallback: 'IPD Management');
    final headerSubtitle = userRole == 'Nurse'
        ? context.tr('ipd_nurse_subtitle', fallback: 'Record vitals, administer medications, and manage nursing updates')
        : userRole == 'Admin'
        ? context.tr('ipd_admin_subtitle', fallback: 'Monitor admissions, bed occupancy, and discharge workflows')
        : context.tr('ipd_doctor_subtitle', fallback: 'Admit patients, review progress, and manage discharge decisions');

    return Container(
      padding: EdgeInsets.fromLTRB(
        widget.isMobile ? 16 : 24,
        24,
        widget.isMobile ? 16 : 24,
        8,
      ),
      child: widget.isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headerTitle,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  headerSubtitle,
                  style: const TextStyle(
                    color: AppTheme.textSecondaryColor,
                    fontSize: 12,
                  ),
                ),
                if (userRole == 'Doctor') ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _showAdmitDialog(),
                      icon: const Icon(Icons.person_add_outlined, size: 18),
                      label: const Text(
                        'Admit Patient',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.dangerColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size(120, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headerTitle,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        headerSubtitle,
                        style: const TextStyle(
                          color: AppTheme.textSecondaryColor,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                if (userRole == 'Doctor')
                  ElevatedButton.icon(
                    onPressed: () => _showAdmitDialog(),
                    icon: const Icon(Icons.person_add_outlined, size: 18),
                    label: const Text(
                      'Admit Patient',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.dangerColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(120, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildStatsRow([bool isNurse = false]) {
    if (widget.isMobile) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: isNurse ? 8 : 12,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 195,
              child: _buildStatCard(
                context.tr('currently_admitted', fallback: 'Currently Admitted'),
                _admittedCount.toString(),
                context.tr('patients_in_wards', fallback: 'Patients in Wards'),
                Icons.bedroom_child_outlined,
                Colors.blue,
                isNurse: isNurse,
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 195,
              child: _buildStatCard(
                context.tr('available_beds', fallback: 'Available Beds'),
                '$_availableBedsCount/${_beds.length}',
                context.tr('ready_for_intake', fallback: 'Ready for intake'),
                Icons.hotel_outlined,
                Colors.green,
                isNurse: isNurse,
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 195,
              child: _buildStatCard(
                context.tr('icu_occupancy', fallback: 'ICU Occupancy'),
                _icuOccupancy.toString(),
                context.tr('critical_cases', fallback: 'Critical cases'),
                Icons.local_hospital_outlined,
                Colors.red,
                isNurse: isNurse,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 24,
        vertical: isNurse ? 16 : 12,
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildStatCard(
              context.tr('currently_admitted', fallback: 'Currently Admitted'),
              _admittedCount.toString(),
              context.tr('patients_in_wards', fallback: 'Patients in Wards'),
              Icons.bedroom_child_outlined,
              Colors.blue,
              isNurse: isNurse,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _buildStatCard(
              context.tr('available_beds', fallback: 'Available Beds'),
              '$_availableBedsCount/${_beds.length}',
              context.tr('ready_for_intake', fallback: 'Ready for intake'),
              Icons.hotel_outlined,
              Colors.green,
              isNurse: isNurse,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _buildStatCard(
              context.tr('icu_occupancy', fallback: 'ICU Occupancy'),
              _icuOccupancy.toString(),
              context.tr('critical_cases', fallback: 'Critical cases'),
              Icons.local_hospital_outlined,
              Colors.red,
              isNurse: isNurse,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    String sub,
    IconData icon,
    Color color, {
    bool isNurse = false,
  }) {
    if (isNurse) {
      return Container(
        padding: EdgeInsets.all(widget.isMobile ? 12 : 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: AppTheme.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(widget.isMobile ? 8 : 12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: widget.isMobile ? 20 : 24),
            ),
            SizedBox(width: widget.isMobile ? 12 : 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: widget.isMobile ? 22 : 28,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: widget.isMobile ? 12 : 14,
                    ),
                  ),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textSecondaryColor,
                      fontSize: widget.isMobile ? 10 : 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(widget.isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(widget.isMobile ? 8 : 12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: widget.isMobile ? 20 : 24),
          ),
          SizedBox(width: widget.isMobile ? 10 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textSecondaryColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: widget.isMobile ? 16 : 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  sub,
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(bool isDoctor) {
    final userRole = Provider.of<AuthProvider>(context).user?.role ?? '';
    final isNurse = userRole == 'Nurse';
    final currentUser = Provider.of<AuthProvider>(context).user;
    final myName = currentUser?.fullname.trim().toLowerCase();
    
    final activeCount = _admissions.where((a) => a['status'] == 'Admitted').length;
    final availableBeds = _availableBedsCount;
    final totalBeds = _beds.length;
    final dischargeCount = _admissions
        .where((a) => a['status'] == 'Discharged')
        .length;
    final icuCount = _icuOccupancy;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: widget.isMobile ? 16 : 24, vertical: 8),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppTheme.borderColor, width: 1),
        ),
      ),
      child: TabBar(
        controller: _tabController,
        labelColor: AppTheme.primaryColor,
        unselectedLabelColor: AppTheme.textSecondaryColor,
        indicatorColor: AppTheme.primaryColor,
        indicatorWeight: 3,
        isScrollable: widget.isMobile,
        tabAlignment: widget.isMobile ? TabAlignment.start : null,
        tabs: [
          Tab(text: '${context.tr('tab_active_wards', fallback: 'Active Wards')} ($activeCount)'),
          Tab(text: '${context.tr('tab_bed_availability', fallback: 'Bed Availability')} ($availableBeds/$totalBeds)'),
          Tab(text: '${context.tr('tab_discharge_summary', fallback: 'Discharge Summary')} ($activeCount Active)'),
          if (isDoctor) Tab(text: '${context.tr('tab_icu_dashboard', fallback: 'ICU Dashboard')} ($icuCount)'),
          if (isNurse) ...[
            Tab(text: '${context.tr('tab_shift_handovers', fallback: 'Shift Handovers')} (${_handoversList.length})'),
            Tab(text: '${context.tr('tab_audit_trail', fallback: 'Audit Trail')} (${_auditTrailList.length})'),
          ],
        ],
      ),
    );
  }

  Widget _buildActiveAdmissionsTab([String userRole = 'Admin']) {
    final isDoctor = userRole == 'Doctor';
    final isNurse = userRole == 'Nurse';

    final active = _admissions.where((a) => a['status'] == 'Admitted').toList();

    if (active.isEmpty) {
      return _buildEmptyState(
        'No active admissions.',
        Icons.hotel_class_outlined,
      );
    }

    final query = _admissionsSearchQuery.toLowerCase().trim();
    final filtered = query.isEmpty
        ? active
        : active.where((a) {
            final name = (a['patient_name'] ?? '').toString().toLowerCase();
            final uhid = (a['uhid'] ?? a['patient_id'] ?? '').toString().toLowerCase();
            final bed = (a['bed_number'] ?? '').toString().toLowerCase();
            final ward = (a['ward_type'] ?? '').toString().toLowerCase();
            return name.contains(query) || uhid.contains(query) || bed.contains(query) || ward.contains(query);
          }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Responsive Patient Search Box
        Padding(
          padding: EdgeInsets.fromLTRB(
            widget.isMobile ? 16 : 24,
            widget.isMobile ? 12 : 16,
            widget.isMobile ? 16 : 24,
            0,
          ),
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: TextField(
              controller: _admissionsSearchController,
              onChanged: (val) {
                setState(() {
                  _admissionsSearchQuery = val;
                });
              },
              decoration: InputDecoration(
                hintText: 'Search admitted patient by name, patient ID, bed, ward...',
                hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade500),
                prefixIcon: const Icon(Icons.search, size: 20, color: AppTheme.primaryColor),
                suffixIcon: _admissionsSearchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18, color: Colors.grey),
                        onPressed: () {
                          _admissionsSearchController.clear();
                          setState(() => _admissionsSearchQuery = '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search_off, size: 48, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        Text(
                          'No admitted patients found matching "$_admissionsSearchQuery"',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Try searching with another patient name, UHID, or bed number.',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.all(widget.isMobile ? 16 : 24),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final adm = filtered[index];
                    final dateStr = DateFormat(
                      'dd/MM/yyyy HH:mm',
                    ).format(DateTime.parse(adm['admission_date']).toLocal());

                    final String rawReason = adm['reason_for_admission'] ?? '';
                    String? assignedNurse;
                    if (rawReason.startsWith('[Assigned Nurse: ')) {
                      final endIdx = rawReason.indexOf(']');
                      if (endIdx != -1) {
                        assignedNurse = rawReason.substring(17, endIdx);
                      }
                    }
                    if (assignedNurse == null || assignedNurse.trim().isEmpty) {
                      final wardShift = _allWardsShiftData.firstWhere(
                        (w) => w['ward_type']?.toString().toLowerCase() == adm['ward_type']?.toString().toLowerCase(),
                        orElse: () => {},
                      );
                      final wardNurse = wardShift['assigned_nurse']?.toString();
                      if (wardNurse != null && wardNurse.isNotEmpty && wardNurse != 'None' && wardNurse != 'Not Assigned') {
                        assignedNurse = wardNurse;
                      }
                    }

                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: widget.isMobile
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                                        child: Text(
                                          adm['patient_name']?[0].toUpperCase() ?? 'P',
                                          style: const TextStyle(
                                            color: AppTheme.primaryColor,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              adm['patient_name'] ?? 'Unknown',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'Bed: ${adm['bed_number']} (${adm['ward_type']})',
                                              style: const TextStyle(
                                                color: AppTheme.textSecondaryColor,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Admitted: $dateStr',
                                    style: const TextStyle(
                                      color: AppTheme.textSecondaryColor,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Treating Doctor: ${adm['doctor_name']}${adm['doctor_display_id'] != null && adm['doctor_display_id'].toString().isNotEmpty ? ' (${adm['doctor_display_id']})' : ''}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (assignedNurse != null) ...[
                                    const SizedBox(height: 6),
                                    _buildAssignedNurseBadge(assignedNurse),
                                  ],
                                  if (isDoctor || isNurse) ...[
                                    const SizedBox(height: 12),
                                    const Divider(),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        if (isDoctor)
                                          ..._buildDoctorAdmissionActions(adm)
                                        else if (isNurse)
                                          ..._buildNurseAdmissionActions(adm),
                                      ],
                                    ),
                                  ],
                                ],
                              )
                            : Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                                    child: Text(
                                      adm['patient_name']?[0].toUpperCase() ?? 'P',
                                      style: const TextStyle(
                                        color: AppTheme.primaryColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          adm['patient_name'] ?? 'Unknown',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Bed: ${adm['bed_number']} (${adm['ward_type']}) • Admitted: $dateStr',
                                          style: const TextStyle(
                                            color: AppTheme.textSecondaryColor,
                                            fontSize: 12,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Treating Doctor: ${adm['doctor_name']}${adm['doctor_display_id'] != null && adm['doctor_display_id'].toString().isNotEmpty ? ' (${adm['doctor_display_id']})' : ''}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (assignedNurse != null) ...[
                                          const SizedBox(height: 6),
                                          _buildAssignedNurseBadge(assignedNurse),
                                        ],
                                      ],
                                    ),
                                  ),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      if (isDoctor)
                                        ..._buildDoctorAdmissionActions(adm)
                                      else if (isNurse)
                                        ..._buildNurseAdmissionActions(adm),
                                    ],
                                  ),
                                ],
                              ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAssignedNurseBadge(String assignedNurse) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.teal.shade50,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.teal.shade100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.person_outline,
            size: 12,
            color: Colors.teal.shade700,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              'Assigned Nurse: $assignedNurse',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.teal.shade700,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildDoctorAdmissionActions(Map<String, dynamic> adm) {
    return [
      ElevatedButton.icon(
        onPressed: () => _showDoctorMonitoringDialog(adm),
        icon: const Icon(
          Icons.medical_services_outlined,
          size: 16,
          color: Colors.white,
        ),
        label: const Text(
          'IPD Monitoring',
          style: TextStyle(color: Colors.white, fontSize: 12),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1A7A4A),
        ),
      ),
      OutlinedButton.icon(
        onPressed: () => _showDoctorDischargeDialog(adm),
        icon: const Icon(Icons.logout, size: 16, color: Colors.red),
        label: const Text(
          'Discharge',
          style: TextStyle(color: Colors.red, fontSize: 12),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.red),
        ),
      ),
    ];
  }

  List<Widget> _buildNurseAdmissionActions(Map<String, dynamic> adm) {
    return [
      ElevatedButton.icon(
        onPressed: () {
          GoRouter.of(context).go(
            AppRoutes.nurseIpdMonitoring,
            extra: adm,
          );
        },
        icon: const Icon(Icons.edit_note, size: 16, color: Colors.white),
        label: Text(
          context.tr('nursing_station', fallback: 'Nursing Station'),
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0F5A8E),
        ),
      ),
      OutlinedButton.icon(
        onPressed: () => _showDischargeDialog(adm),
        icon: const Icon(Icons.logout, size: 16, color: Colors.red),
        label: Text(
          context.tr('discharge_btn', fallback: 'Discharge'),
          style: const TextStyle(color: Colors.red, fontSize: 12),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.red),
        ),
      ),
    ];
  }

  // Pending admissions are handled directly by the Admission Counter

  Widget _buildBedAvailabilityTab([bool isNurse = false]) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(widget.isMobile ? 16 : 24),
      child: InteractiveWardBedGrid(
        beds: _beds,
        isMobile: widget.isMobile,
        compactMode: isNurse,
        onRefresh: _loadData,
        onStatusChanged: (bed, newStatus) async {
          final bedId = bed['id'];
          if (bedId == null) return;
          final bool hasActivePatient = bed['admission_id'] != null ||
              (bed['patient_name'] != null && bed['patient_name'].toString().trim().isNotEmpty) ||
              (bed['status']?.toString().toLowerCase() == 'occupied');
          if (hasActivePatient && newStatus == 'Available') {
            final pName = bed['patient_name'] ?? 'admitted patient';
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Cannot mark bed ${bed['bed_number']} as Available. Active patient "$pName" is assigned to this bed. Complete the discharge process first.'),
                backgroundColor: AppTheme.dangerColor,
              ),
            );
            return;
          }
          try {
            await _ipdController.updateBedStatus(id: bedId, status: newStatus);
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Bed ${bed['bed_number']} status changed to $newStatus'),
                  backgroundColor: Colors.green,
                ),
              );
            }
            _loadData();
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Error updating bed: $e'),
                  backgroundColor: AppTheme.dangerColor,
                ),
              );
            }
          }
        },
        onOpenPatientDetail: (bed) {
          final admissionId = bed['admission_id'];
          if (admissionId != null) {
            final adm = _admissions.firstWhere(
              (a) => a['id'] == admissionId,
              orElse: () => {
                'id': admissionId,
                'patient_id': bed['patient_id'],
                'patient_name': bed['patient_name'],
                'doctor_name': bed['doctor_name'],
                'bed_number': bed['bed_number'],
                'ward_type': bed['ward_type'],
                'status': 'Admitted',
                'admission_date': bed['admission_date'],
              },
            );
            final role = Provider.of<AuthProvider>(context, listen: false).user?.role ?? '';
            if (role == 'Doctor' || role == 'Anaesthetist') {
              GoRouter.of(context).go(AppRoutes.doctorIpdMonitoring, extra: adm);
            } else if (role == 'Nurse' || role == 'Head Nurse') {
              GoRouter.of(context).go(AppRoutes.nurseIpdMonitoring, extra: adm);
            } else {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => IPDPatientDetailPage(admission: adm),
                ),
              ).then((_) => _loadData());
            }
          }
        },
      ),
    );
  }


  Widget _buildCriticalIcuAlertBanner() {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: widget.isMobile ? 16 : 24,
        vertical: 8,
      ),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withOpacity(0.08),
            blurRadius: 8,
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
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.red.shade100,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'CRITICAL ICU ALERT (${_activeIcuAlerts.length} Active)',
                  style: const TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'URGENT',
                  style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._activeIcuAlerts.take(3).map((alert) {
            final alertId = alert['id'];
            final patientName = alert['patient_name'] ?? 'ICU Patient';
            final bedNum = alert['bed_number'] ?? '--';
            final alertMsg = alert['alert_message'] ?? alert['alert_type'] ?? 'Abnormal Vitals';

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.circle, size: 6, color: Colors.red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$patientName (Bed $bedNum): ',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87),
                          ),
                          TextSpan(
                            text: alertMsg,
                            style: TextStyle(fontSize: 13, color: Colors.red.shade900),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (alertId != null)
                    SizedBox(
                      height: 32,
                      child: ElevatedButton.icon(
                        onPressed: () => _resolveIcuAlert(alertId),
                        icon: const Icon(Icons.check, size: 15, color: Colors.white),
                        label: const Text(
                          'Resolve',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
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
    );
  }

  Future<void> _resolveIcuAlert(int alertId) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: Colors.green),
            SizedBox(width: 8),
            Text('Resolve Critical ICU Alert', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text('Are you sure you want to acknowledge and mark this ICU alert as resolved?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Resolve Alert', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final res = await ApiService.post('${_ipdController.baseUrl}/ipd/icu-alerts/$alertId/resolve', {});
      if (res.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ICU Critical Alert has been acknowledged and resolved.'),
              backgroundColor: Colors.green,
            ),
          );
        }
        _loadData();
      } else {
        throw Exception('Failed to resolve alert');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error resolving alert: $e'), backgroundColor: AppTheme.dangerColor),
        );
      }
    }
  }

  Widget _buildDischargeHistoryTab() {
    final activeInpatients = _admissions
        .where((a) => a['status'] == 'Admitted')
        .toList();
    final discharged = _admissions
        .where((a) => a['status'] == 'Discharged')
        .toList();

    return Padding(
      padding: EdgeInsets.all(widget.isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sub-navigation bar between Active Inpatients and Discharged History
          Container(
            width: widget.isMobile ? double.infinity : null,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: widget.isMobile ? MainAxisSize.max : MainAxisSize.min,
              children: [
                _buildSubTabButton(
                  title: widget.isMobile
                      ? 'Active (${activeInpatients.length})'
                      : 'Active Inpatients (${activeInpatients.length})',
                  isSelected: _dischargeSummarySubTab == 0,
                  onTap: () => setState(() => _dischargeSummarySubTab = 0),
                  icon: Icons.personal_injury_outlined,
                  expand: widget.isMobile,
                ),
                SizedBox(width: widget.isMobile ? 4 : 6),
                _buildSubTabButton(
                  title: widget.isMobile
                      ? 'History (${discharged.length})'
                      : 'Discharged History (${discharged.length})',
                  isSelected: _dischargeSummarySubTab == 1,
                  onTap: () => setState(() => _dischargeSummarySubTab = 1),
                  icon: Icons.history,
                  expand: widget.isMobile,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _dischargeSummarySubTab == 0
                ? _buildActiveInpatientsForDischarge(activeInpatients)
                : _buildDischargedRecordsList(discharged),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveInpatientsForDischarge(List<Map<String, dynamic>> activeInpatients) {
    if (activeInpatients.isEmpty) {
      return _buildEmptyState('No active inpatients available for discharge summary.', Icons.hotel_class_outlined);
    }
    return ListView.builder(
      itemCount: activeInpatients.length,
      itemBuilder: (context, index) {
        final adm = activeInpatients[index];
        final admitDateStr = adm['admission_date'] != null
            ? DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(adm['admission_date']).toLocal())
            : '--';

        final Widget generateBtn = ElevatedButton.icon(
          onPressed: () {
            if (_isDoctor) {
              _showDoctorDischargeDialog(adm);
            } else {
              _showDischargeDialog(adm);
            }
          },
          icon: const Icon(Icons.description_outlined, size: 16, color: Colors.white),
          label: const Text('Generate Discharge Summary', style: TextStyle(color: Colors.white, fontSize: 12)),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0F5A8E),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        );

        final Widget patientDetails = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              adm['patient_name'] ?? 'Unknown Patient',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 4),
            Text(
              'Ward: ${adm['ward_type'] ?? 'General'} • Bed: ${adm['bed_number'] ?? '--'} • Admitted: $admitDateStr',
              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
            ),
            if (adm['doctor_name'] != null) ...[
              const SizedBox(height: 2),
              Text(
                'Treating Doctor: ${adm['doctor_name']}',
                style: const TextStyle(fontSize: 12, color: Colors.black87),
              ),
            ],
          ],
        );

        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: widget.isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                            child: const Icon(Icons.person, color: AppTheme.primaryColor),
                          ),
                          const SizedBox(width: 14),
                          Expanded(child: patientDetails),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: generateBtn,
                      ),
                    ],
                  )
                : Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                        child: const Icon(Icons.person, color: AppTheme.primaryColor),
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: patientDetails),
                      const SizedBox(width: 12),
                      generateBtn,
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildDischargedRecordsList(List<Map<String, dynamic>> discharged) {
    if (discharged.isEmpty) {
      return _buildEmptyState('No discharged records.', Icons.history);
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        widget.isMobile ? 16 : 24,
        widget.isMobile ? 16 : 24,
        widget.isMobile ? 16 : 24,
        widget.isMobile ? 84 : 24,
      ),
      itemCount: discharged.length,
      itemBuilder: (context, index) {
        final adm = discharged[index];
        final dischargeDateStr = adm['discharge_date'] != null
            ? DateFormat(
                'dd/MM/yyyy HH:mm',
              ).format(DateTime.parse(adm['discharge_date']).toLocal())
            : '--';
        final doctorId = adm['doctor_display_id'] != null &&
                adm['doctor_display_id'].toString().isNotEmpty
            ? ' (${adm['doctor_display_id']})'
            : '';

        final Widget leadingAvatar = CircleAvatar(
          backgroundColor: Colors.grey.shade100,
          child: const Icon(
            Icons.assignment_turned_in,
            color: Colors.green,
          ),
        );
        final Widget titleText = Text(
          adm['patient_name'] ?? 'Unknown',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        );
        final Widget subtitleText = Text(
          'Bed: ${adm['bed_number']} • Discharged: $dischargeDateStr\nDoctor: ${adm['doctor_name']}$doctorId',
          style: const TextStyle(height: 1.5, fontSize: 12),
        );
        final Widget viewSummaryBtn = TextButton.icon(
          onPressed: () => _showDischargeSummaryView(adm),
          icon: const Icon(Icons.description_outlined, size: 16),
          label: Text(context.tr('view_summary', fallback: 'View Summary')),
        );

        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: widget.isMobile
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          leadingAvatar,
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                titleText,
                                const SizedBox(height: 4),
                                subtitleText,
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Divider(height: 1),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: viewSummaryBtn,
                      ),
                    ],
                  ),
                )
              : ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: leadingAvatar,
                  title: titleText,
                  subtitle: subtitleText,
                  trailing: viewSummaryBtn,
                ),
        );
      },
    );
  }

  Widget _buildSubTabButton({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
    required IconData icon,
    bool expand = false,
  }) {
    final button = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: widget.isMobile ? 8 : 14,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: widget.isMobile ? 14 : 15,
              color: isSelected ? AppTheme.primaryColor : AppTheme.textSecondaryColor,
            ),
            SizedBox(width: widget.isMobile ? 4 : 6),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: widget.isMobile ? 11.5 : 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? AppTheme.primaryColor : AppTheme.textSecondaryColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (expand) {
      return Expanded(child: button);
    }
    return button;
  }

  // ─── ICU Dashboard (Doctor-only) ─────────────────────────────────────────
  Widget _buildICUDashboardTab() {
    final icuPatients = _admissions
        .where((a) => a['status'] == 'Admitted' && a['ward_type'] == 'ICU')
        .toList();
    if (icuPatients.isEmpty) {
      return _buildEmptyState(
        'No patients in ICU currently.',
        Icons.local_hospital_outlined,
      );
    }
    return ListView.builder(
      padding: EdgeInsets.all(widget.isMobile ? 16 : 24),
      itemCount: icuPatients.length,
      itemBuilder: (context, index) {
        final adm = icuPatients[index];
        final alerts = _buildICUAlerts(adm);
        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: alerts.isNotEmpty
                  ? Colors.red.shade200
                  : Colors.grey.shade200,
              width: alerts.isNotEmpty ? 1.5 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: alerts.isNotEmpty
                            ? Colors.red.shade50
                            : Colors.green.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        alerts.isNotEmpty
                            ? Icons.warning_amber_rounded
                            : Icons.check_circle_outline,
                        color: alerts.isNotEmpty ? Colors.red : Colors.green,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            adm['patient_name'] ?? 'Unknown',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            'Bed: ${adm['bed_number']} • Dr. ${adm['doctor_name']}${adm['doctor_display_id'] != null && adm['doctor_display_id'].toString().isNotEmpty ? ' (${adm['doctor_display_id']})' : ''}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (alerts.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Text(
                          '${alerts.length} Alert${alerts.length > 1 ? 's' : ''}',
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
                if (alerts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ...alerts.map(
                    (alert) => Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: alert['color'] == 'red'
                            ? Colors.red.shade50
                            : Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: alert['color'] == 'red'
                              ? Colors.red.shade200
                              : Colors.orange.shade200,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_outlined,
                            size: 14,
                            color: alert['color'] == 'red'
                                ? Colors.red.shade700
                                : Colors.orange.shade700,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              alert['message'] as String,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: alert['color'] == 'red'
                                    ? Colors.red.shade800
                                    : Colors.orange.shade800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: () async {
                              final matchedDbAlert = _activeIcuAlerts.firstWhere(
                                (a) => a['admission_id'] == adm['id'],
                                orElse: () => {},
                              );
                              final alertId = matchedDbAlert['id'];
                              if (alertId != null) {
                                await _resolveIcuAlert(alertId);
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('ICU Alert acknowledged and noted.'),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.check, size: 12, color: Colors.white),
                            label: const Text('Resolve', style: TextStyle(color: Colors.white, fontSize: 11)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green.shade700,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                // Last vitals summary
                _buildLastVitalsSummary(adm),
                const SizedBox(height: 12),
                if (widget.isMobile) ...[
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _showDoctorMonitoringDialog(adm),
                          icon: const Icon(
                            Icons.medical_services_outlined,
                            size: 14,
                            color: Colors.white,
                          ),
                          label: const Text(
                            'Monitor & Notes',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white, fontSize: 11),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1A7A4A),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _showEmergencyInterventionDialog(adm),
                          icon: const Icon(
                            Icons.emergency_outlined,
                            size: 14,
                            color: Colors.deepOrange,
                          ),
                          label: const Text(
                            'Emergency Action',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.deepOrange,
                              fontSize: 11,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.deepOrange),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _showDoctorDischargeDialog(adm),
                      icon: const Icon(
                        Icons.logout,
                        size: 14,
                        color: Colors.red,
                      ),
                      label: const Text(
                        'Discharge',
                        style: TextStyle(color: Colors.red, fontSize: 11),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ] else ...[
                  Row(
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _showDoctorMonitoringDialog(adm),
                        icon: const Icon(
                          Icons.medical_services_outlined,
                          size: 15,
                          color: Colors.white,
                        ),
                        label: const Text(
                          'Monitor & Notes',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1A7A4A),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => _showEmergencyInterventionDialog(adm),
                        icon: const Icon(
                          Icons.emergency_outlined,
                          size: 15,
                          color: Colors.deepOrange,
                        ),
                        label: const Text(
                          'Emergency Action',
                          style: TextStyle(
                            color: Colors.deepOrange,
                            fontSize: 12,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.deepOrange),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => _showDoctorDischargeDialog(adm),
                        icon: const Icon(
                          Icons.logout,
                          size: 15,
                          color: Colors.red,
                        ),
                        label: const Text(
                          'Discharge',
                          style: TextStyle(color: Colors.red, fontSize: 12),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  List<Map<String, String>> _buildICUAlerts(Map<String, dynamic> adm) {
    final alerts = <Map<String, String>>[];
    final updates = _getUpdates(adm);
    if (updates.isEmpty) return alerts;
    final latest = updates.last;

    // Blood pressure
    final bpStr = latest['blood_pressure']?.toString() ?? '--';
    if (bpStr != '--') {
      try {
        final parts = bpStr.split('/');
        final sys = int.parse(parts[0].trim());
        final dias = parts.length > 1 ? int.parse(parts[1].trim()) : 0;
        if (sys >= 180 || dias >= 120) {
          alerts.add({
            'message': 'BP Critical: $bpStr mmHg (Hypertensive Crisis)',
            'color': 'red',
          });
        } else if (sys >= 140 || dias >= 90) {
          alerts.add({
            'message': 'BP Elevated: $bpStr mmHg',
            'color': 'orange',
          });
        } else if (sys < 90) {
          alerts.add({
            'message': 'BP Low: $bpStr mmHg (Hypotension)',
            'color': 'red',
          });
        }
      } catch (_) {}
    }

    // Temperature
    final tempStr = latest['temperature']?.toString() ?? '--';
    if (tempStr != '--') {
      try {
        final temp = double.parse(tempStr);
        if (temp >= 104) {
          alerts.add({
            'message': 'Temp Critical: ${temp}°F (High Fever)',
            'color': 'red',
          });
        } else if (temp >= 100.4) {
          alerts.add({
            'message': 'Temp Elevated: ${temp}°F (Fever)',
            'color': 'orange',
          });
        } else if (temp < 95) {
          alerts.add({
            'message': 'Temp Low: ${temp}°F (Hypothermia)',
            'color': 'red',
          });
        }
      } catch (_) {}
    }

    // Pulse
    final pulseStr = latest['pulse']?.toString() ?? '--';
    if (pulseStr != '--') {
      try {
        final pulse = int.parse(pulseStr);
        if (pulse > 150) {
          alerts.add({
            'message': 'Pulse Critical: $pulse bpm (Tachycardia)',
            'color': 'red',
          });
        } else if (pulse < 40) {
          alerts.add({
            'message': 'Pulse Critical: $pulse bpm (Bradycardia)',
            'color': 'red',
          });
        }
      } catch (_) {}
    }

    // Sugar
    final sugarStr = latest['sugar_level']?.toString() ?? '--';
    if (sugarStr != '--') {
      try {
        final sugar = double.parse(sugarStr);
        if (sugar > 400) {
          alerts.add({
            'message': 'Sugar Critical: ${sugar} mg/dL (Hyperglycemia)',
            'color': 'red',
          });
        } else if (sugar < 50) {
          alerts.add({
            'message': 'Sugar Critical: ${sugar} mg/dL (Hypoglycemia)',
            'color': 'red',
          });
        }
      } catch (_) {}
    }

    return alerts;
  }

  List<dynamic> _getUpdates(Map<String, dynamic> adm) {
    if (adm['daily_updates'] == null) return [];
    if (adm['daily_updates'] is List) return adm['daily_updates'] as List;
    try {
      return jsonDecode(adm['daily_updates'].toString()) as List;
    } catch (_) {
      return [];
    }
  }

  Widget _buildLastVitalsSummary(Map<String, dynamic> adm) {
    final updates = _getUpdates(adm);
    if (updates.isEmpty) {
      return const Text(
        'No vitals recorded yet.',
        style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
      );
    }
    final latest = updates.last;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildVitalChip(
            'BP',
            latest['blood_pressure'] ?? '--',
            Icons.favorite_outline,
          ),
          _buildVitalChip(
            'Temp',
            '${latest['temperature'] ?? '--'}°F',
            Icons.thermostat_outlined,
          ),
          _buildVitalChip(
            'Pulse',
            '${latest['pulse'] ?? '--'} bpm',
            Icons.monitor_heart_outlined,
          ),
          _buildVitalChip(
            'Sugar',
            '${latest['sugar_level'] ?? '--'}',
            Icons.water_drop_outlined,
          ),
        ],
      ),
    );
  }

  Widget _buildVitalChip(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 16, color: AppTheme.primaryColor),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            color: AppTheme.textSecondaryColor,
          ),
        ),
      ],
    );
  }

  // ─── Doctor IPD Monitoring Dialog (Step 6) ───────────────────────────────
  void _showDoctorMonitoringDialog(Map<String, dynamic> admission) {
    final progressController = TextEditingController();
    final diagnosisController = TextEditingController();
    final medicationController = TextEditingController();
    final doctorName =
        Provider.of<AuthProvider>(context, listen: false).user?.fullname ??
        'Doctor';

    List<dynamic> updates = _getUpdates(admission);

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  const Icon(
                    Icons.medical_services_outlined,
                    color: Color(0xFF1A7A4A),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'IPD Monitoring: ${admission['patient_name']}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 680,
                height: 520,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Left: Progress Note Entry
                    Expanded(
                      flex: 4,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionLabel('Patient Info'),
                            const SizedBox(height: 8),
                            _infoRow(
                              'Ward / Bed',
                              '${admission['ward_type']} / ${admission['bed_number']}',
                            ),
                            _infoRow(
                              'Doctor',
                              '${admission['doctor_name'] ?? '--'}${admission['doctor_display_id'] != null && admission['doctor_display_id'].toString().isNotEmpty ? ' (${admission['doctor_display_id']})' : ''}',
                            ),
                            const SizedBox(height: 20),
                            _sectionLabel('Add Progress Note'),
                            const SizedBox(height: 10),
                            TextField(
                              controller: diagnosisController,
                              decoration: const InputDecoration(
                                labelText: 'Updated Diagnosis / Findings',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              maxLines: 2,
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: medicationController,
                              decoration: const InputDecoration(
                                labelText: 'Medication / Treatment Changes',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: progressController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Progress Note / Observations *',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  if (progressController.text.trim().isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Progress note is required',
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                    return;
                                  }
                                  final noteText = [
                                    if (diagnosisController.text
                                        .trim()
                                        .isNotEmpty)
                                      'Diagnosis: ${diagnosisController.text.trim()}',
                                    if (medicationController.text
                                        .trim()
                                        .isNotEmpty)
                                      'Medication: ${medicationController.text.trim()}',
                                    progressController.text.trim(),
                                  ].join(' | ');

                                  try {
                                    await _ipdController.addDoctorProgressNote(
                                      admission['id'],
                                      {
                                        'nurse_name': doctorName,
                                        'notes': noteText,
                                        'temperature': '--',
                                        'blood_pressure': '--',
                                        'sugar_level': '--',
                                        'pulse': '--',
                                      },
                                    );
                                    // Reload and refresh
                                    final freshAdms = await _ipdController
                                        .fetchAdmissions();
                                    final freshAdm = freshAdms.firstWhere(
                                      (e) => e['id'] == admission['id'],
                                      orElse: () => admission,
                                    );
                                    setDialogState(() {
                                      updates = _getUpdates(freshAdm);
                                      progressController.clear();
                                      diagnosisController.clear();
                                      medicationController.clear();
                                    });
                                    _loadData();
                                    AppNotification.showSuccess(
                                      context,
                                      'Progress note saved.',
                                      atTop: true,
                                    );
                                  } catch (e) {
                                    AppNotification.showError(
                                      context,
                                      'Error: $e',
                                      atTop: true,
                                    );
                                  }
                                },
                                icon: const Icon(
                                  Icons.save_outlined,
                                  size: 16,
                                  color: Colors.white,
                                ),
                                label: const Text(
                                  'Save Progress Note',
                                  style: TextStyle(color: Colors.white),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1A7A4A),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const VerticalDivider(width: 24),
                    // Right: Timeline of notes
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionLabel('Progress Notes / Vitals History'),
                          const SizedBox(height: 10),
                          Expanded(
                            child: updates.isEmpty
                                ? const Center(
                                    child: Text(
                                      'No entries recorded yet.',
                                      style: TextStyle(
                                        color: Colors.grey,
                                        fontSize: 12,
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    itemCount: updates.length,
                                    reverse: true,
                                    itemBuilder: (ctx, idx) {
                                      final item =
                                          updates[updates.length - 1 - idx];
                                      final dp = DateTime.parse(
                                        item['date'],
                                      ).toLocal();
                                      final displayDate = DateFormat(
                                        'dd/MM HH:mm',
                                      ).format(dp);
                                      final isDoctor =
                                          !(item['nurse_name']
                                                  ?.toString()
                                                  .toLowerCase()
                                                  .startsWith('nurse') ??
                                              false);
                                      return Card(
                                        color: isDoctor
                                            ? const Color(0xFFF0FFF4)
                                            : Colors.grey.shade50,
                                        elevation: 0,
                                        margin: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          side: BorderSide(
                                            color: isDoctor
                                                ? const Color(0xFFA7F3D0)
                                                : Colors.grey.shade200,
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(10),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Text(
                                                    displayDate,
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 11,
                                                      color: isDoctor
                                                          ? const Color(
                                                              0xFF1A7A4A,
                                                            )
                                                          : AppTheme
                                                                .primaryColor,
                                                    ),
                                                  ),
                                                  Row(
                                                    children: [
                                                      Icon(
                                                        isDoctor
                                                            ? Icons
                                                                  .medical_services_outlined
                                                            : Icons
                                                                  .person_outline,
                                                        size: 12,
                                                        color: Colors
                                                            .grey
                                                            .shade500,
                                                      ),
                                                      const SizedBox(width: 2),
                                                      Text(
                                                        item['nurse_name'] ??
                                                            '',
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          color: Colors
                                                              .grey
                                                              .shade600,
                                                          fontStyle:
                                                              FontStyle.italic,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                              if (item['blood_pressure'] !=
                                                      '--' ||
                                                  item['temperature'] != '--')
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: 4,
                                                      ),
                                                  child: Text(
                                                    'BP: ${item['blood_pressure']} | Temp: ${item['temperature']}°F | Sugar: ${item['sugar_level']} | Pulse: ${item['pulse']}',
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              const SizedBox(height: 4),
                                              Text(
                                                item['notes'] ?? '',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ─── Emergency Intervention Dialog ───────────────────────────────────────
  void _showEmergencyInterventionDialog(Map<String, dynamic> admission) {
    final actionController = TextEditingController();
    final doctorName =
        Provider.of<AuthProvider>(context, listen: false).user?.fullname ??
        'Doctor';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.deepOrange.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.emergency_outlined,
                color: Colors.deepOrange,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Emergency Intervention',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  Text(
                    admission['patient_name'] ?? '',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.deepOrange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.deepOrange.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.deepOrange.shade700,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'This intervention will be logged as a critical progress note on the patient record.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Intervention Action / Order',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: actionController,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText:
                      'Describe the emergency action taken (e.g. administered adrenaline, CPR initiated, transferred to ventilator)...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              if (actionController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please describe the intervention'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              try {
                await _ipdController.addDoctorProgressNote(admission['id'], {
                  'nurse_name': doctorName,
                  'notes':
                      '[EMERGENCY INTERVENTION] ${actionController.text.trim()}',
                  'temperature': '--',
                  'blood_pressure': '--',
                  'sugar_level': '--',
                  'pulse': '--',
                });
                Navigator.pop(context);
                _loadData();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Emergency intervention logged.'),
                    backgroundColor: Colors.deepOrange,
                  ),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            icon: const Icon(
              Icons.save_outlined,
              size: 16,
              color: Colors.white,
            ),
            label: const Text(
              'Log Intervention',
              style: TextStyle(color: Colors.white),
            ),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.deepOrange),
          ),
        ],
      ),
    );
  }

  // ─── Helper section label & info row ────────────────────────────────────
  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 13,
        color: AppTheme.primaryColor,
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String text, IconData icon) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 48, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: const TextStyle(
                    color: AppTheme.textSecondaryColor,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAdmitDialog() {
    final userRole =
        Provider.of<AuthProvider>(context, listen: false).user?.role ?? 'Admin';
    final doctorName =
        Provider.of<AuthProvider>(context, listen: false).user?.fullname ?? '';
    final isDoctor = userRole == 'Doctor';

    if (isDoctor) {
      _showDoctorAdmitDialog(doctorName);
    } else {
      _showAdminAdmitDialog();
    }
  }

  // ─── Doctor Admit: send to queue OR allocate bed directly ────────────────
  void _showDoctorAdmitDialog(String doctorName) {
    int? selectedPatientId;
    bool allocateNow = false;
    String? selectedWardType;
    String? selectedBedNumber;
    String? selectedNurseName;
    List<String> availableBeds = [];
    bool isSubmitting = false;
    final TextEditingController reasonController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final activeAdmission = _admissions.firstWhere(
              (a) =>
                  (a['status'] == 'Admitted' ||
                      a['status'] == 'Pending Allocation') &&
                  a['patient_id']?.toString() ==
                      selectedPatientId?.toString(),
              orElse: () => {},
            );
            final bool hasActiveBed = activeAdmission.isNotEmpty;

            void updateBeds(String? ward) {
              setDialogState(() {
                selectedWardType = ward;
                selectedBedNumber = null;
                availableBeds = ward == null
                    ? []
                    : _beds
                          .where(
                            (b) =>
                                b['ward_type'] == ward &&
                                b['status'] == 'Available',
                          )
                          .map((b) => b['bed_number'].toString())
                          .toList();
              });
            }

            bool isDirty() {
              return selectedPatientId != null ||
                  reasonController.text.trim().isNotEmpty ||
                  selectedNurseName != null ||
                  selectedWardType != null ||
                  selectedBedNumber != null;
            }

            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, result) {
                if (didPop) return;
                DiscardDialogHelper.handleCancelOrDismiss(ctx, isDirty: isDirty());
              },
              child: AlertDialog(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.dangerColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.person_add_outlined,
                        color: AppTheme.dangerColor,
                        size: 20,
                      ),
                    ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Admit Patient to IPD',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        allocateNow
                            ? 'Bed allocated directly'
                            : 'Nurse will allocate the bed',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Admission mode toggle ──
                        Container(
                          decoration: BoxDecoration(
                            color: AppTheme.backgroundColor,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          padding: const EdgeInsets.all(4),
                          child: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () =>
                                      setDialogState(() => allocateNow = false),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: !allocateNow
                                          ? Colors.white
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                      boxShadow: !allocateNow
                                          ? [
                                              BoxShadow(
                                                color: Colors.black.withOpacity(
                                                  0.06,
                                                ),
                                                blurRadius: 4,
                                              ),
                                            ]
                                          : [],
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.send_outlined,
                                          size: 14,
                                          color: !allocateNow
                                              ? AppTheme.primaryColor
                                              : Colors.grey,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Send to Queue',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: !allocateNow
                                                ? AppTheme.primaryColor
                                                : Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () =>
                                      setDialogState(() => allocateNow = true),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: allocateNow
                                          ? Colors.white
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                      boxShadow: allocateNow
                                          ? [
                                              BoxShadow(
                                                color: Colors.black.withOpacity(
                                                  0.06,
                                                ),
                                                blurRadius: 4,
                                              ),
                                            ]
                                          : [],
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.bed_outlined,
                                          size: 14,
                                          color: allocateNow
                                              ? Colors.orange.shade700
                                              : Colors.grey,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Allocate Now',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: allocateNow
                                                ? Colors.orange.shade700
                                                : Colors.grey,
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
                        const SizedBox(height: 14),

                        // ── Info banner ──
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: allocateNow
                              ? Container(
                                  key: const ValueKey('now'),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.orange.shade200,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.bolt,
                                        color: Colors.orange.shade700,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 8),
                                      const Expanded(
                                        child: Text(
                                          'Patient will be admitted directly to the selected bed — no nurse queue needed.',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : Container(
                                  key: const ValueKey('queue'),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.blue.shade200,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.info_outline,
                                        color: Colors.blue.shade600,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 8),
                                      const Expanded(
                                        child: Text(
                                          'Request sent to the Pending Admissions queue. Nurse will allocate the bed.',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                        const SizedBox(height: 16),

                        // ── Patient picker ──
                        const Text.rich(
                          TextSpan(
                            text: 'Select Patient',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            children: [
                              TextSpan(
                                text: ' *',
                                style: TextStyle(color: Colors.red),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        CustomDropdownSearch(
                          label: '',
                          hint: 'Select Patient',
                          value: selectedPatientId?.toString(),
                          dropdownMap: {
                            for (var p in _patients)
                              p.id.toString():
                                  '${p.name} (${p.patientId ?? p.id})',
                          },
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return 'Please select a patient';
                            }
                            final pid = int.tryParse(val);
                            final existing = _admissions.firstWhere(
                              (a) =>
                                  (a['status'] == 'Admitted' ||
                                      a['status'] == 'Pending Allocation') &&
                                  a['patient_id']?.toString() ==
                                      pid?.toString(),
                              orElse: () => {},
                            );
                            if (existing.isNotEmpty) {
                              final bedInfo = existing['bed_number'] != null
                                  ? 'Bed ${existing['bed_number']} in '
                                  : '';
                              return 'Patient already has an active admission (${bedInfo}${existing['ward_type']} Ward).';
                            }
                            return null;
                          },
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(
                                () => selectedPatientId = int.tryParse(val),
                              );
                            }
                          },
                        ),
                        if (hasActiveBed) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.dangerColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppTheme.dangerColor.withOpacity(0.4),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  size: 18,
                                  color: AppTheme.dangerColor,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'This patient is currently admitted to Bed ${activeAdmission['bed_number']} (${activeAdmission['ward_type']} Ward). A patient cannot be admitted to multiple beds simultaneously.',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.dangerColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),

                        // ── Reason ──
                        const Text.rich(
                          TextSpan(
                            text: 'Reason for Admission',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            children: [
                              TextSpan(
                                text: ' *',
                                style: TextStyle(color: Colors.red),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: reasonController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText:
                                'Describe the medical reason for IPD admission...',
                            hintStyle: TextStyle(
                              color: Colors.grey.shade400,
                              fontSize: 12,
                            ),
                            filled: true,
                            fillColor: AppTheme.backgroundColor,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: AppTheme.primaryColor,
                              ),
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Please enter reason for admission';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Assign to Nurse (Optional)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        CustomDropdownSearch(
                          label: '',
                          hint: 'Select nurse to assign',
                          value: selectedNurseName,
                          dropdownMap: {
                            for (var n in _nurses)
                              n['name'].toString():
                                  "${n['name']} (${n['department'] ?? 'General'})",
                          },
                          onChanged: (v) =>
                              setDialogState(() => selectedNurseName = v),
                        ),

                        // ── Allocate Now: ward + bed ──
                        if (allocateNow) ...[
                          const SizedBox(height: 16),
                          const Text.rich(
                            TextSpan(
                              text: 'Select Ward Type',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                              children: [
                                TextSpan(
                                  text: ' *',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          CustomDropdownSearch(
                            label: '',
                            hint: 'Select Ward Type',
                            value: selectedWardType,
                            dropdownItems: const [
                              'General',
                              'Semi-Private',
                              'Private',
                              'ICU',
                            ],
                            onChanged: updateBeds,
                            validator: allocateNow
                                ? (v) => (v == null || v.isEmpty)
                                      ? 'Please select a ward'
                                      : null
                                : null,
                          ),
                          const SizedBox(height: 16),
                          const Text.rich(
                            TextSpan(
                              text: 'Available Bed',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                              children: [
                                TextSpan(
                                  text: ' *',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          CustomDropdownSearch(
                            label: 'Available Beds',
                            hint: selectedWardType == null
                                ? 'Select ward first'
                                : availableBeds.isEmpty
                                ? 'No beds available in the selected ward.'
                                : 'Select bed',
                            value: selectedBedNumber,
                            emptyMessage: selectedWardType == null
                                ? 'Please select a ward first'
                                : 'No beds available in the selected ward.',
                            dropdownMap: {
                              for (var b in availableBeds) b: 'Bed $b',
                            },
                            onChanged: (v) =>
                                setDialogState(() => selectedBedNumber = v),
                            validator: allocateNow
                                ? (v) => (v == null || v.isEmpty)
                                      ? 'Please select a bed'
                                      : null
                                : null,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                OutlinedButton(
                  onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(ctx, isDirty: isDirty()),
                  style: AppTheme.cancelButton,
                  child: const Text('Cancel'),
                ),
                StatefulBuilder(
                  builder: (ctx2, setBtn) => ElevatedButton.icon(
                    onPressed: (isSubmitting || hasActiveBed)
                        ? null
                        : () async {
                            if (!formKey.currentState!.validate()) return;
                            setBtn(() => isSubmitting = true);
                            try {
                              final reason = selectedNurseName != null
                                  ? '[Assigned Nurse: $selectedNurseName] ${reasonController.text.trim()}'
                                  : reasonController.text.trim();
                              if (allocateNow) {
                                // Direct admission with bed allocation
                                await _ipdController.createAdmission({
                                  'patient_id': selectedPatientId,
                                  'doctor_name': doctorName,
                                  'bed_number': selectedBedNumber,
                                  'ward_type': selectedWardType,
                                  'reason_for_admission': reason,
                                });
                                Navigator.pop(ctx);
                                _loadData();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Patient admitted and bed allocated successfully!',
                                    ),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              } else {
                                // Send to pending queue
                                await _ipdController.createPendingAdmission({
                                  'patient_id': selectedPatientId,
                                  'doctor_name': doctorName,
                                  'reason_for_admission': reason,
                                });
                                Navigator.pop(ctx);
                                _loadData();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Admission request sent. Nurse will allocate a bed.',
                                    ),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              }
                            } catch (e) {
                              setBtn(() => isSubmitting = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Error: $e'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          },
                    icon: isSubmitting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            allocateNow
                                ? Icons.bed_outlined
                                : Icons.send_outlined,
                            size: 16,
                            color: Colors.white,
                          ),
                    label: Text(
                      isSubmitting
                          ? 'Submitting...'
                          : allocateNow
                          ? 'Admit Patient'
                          : 'Send Request',
                      style: const TextStyle(color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: allocateNow
                          ? Colors.orange.shade700
                          : AppTheme.dangerColor,
                      minimumSize: const Size(130, 48),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
  }

  // ─── Admin/Nurse Full Admit Dialog ────────────────────────────────────────
  void _showAdminAdmitDialog() {
    int? selectedPatientId;
    String? selectedBedNumber;
    String? selectedWardType;
    String? selectedDoctorName;
    String? selectedNurseName;
    final TextEditingController reasonController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    List<String> availableBeds = [];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final activeAdmission = _admissions.firstWhere(
              (a) =>
                  (a['status'] == 'Admitted' ||
                      a['status'] == 'Pending Allocation') &&
                  a['patient_id']?.toString() ==
                      selectedPatientId?.toString(),
              orElse: () => {},
            );
            final bool hasActiveBed = activeAdmission.isNotEmpty;

            void updateBedsForWard(String? ward) {
              setDialogState(() {
                selectedWardType = ward;
                selectedBedNumber = null;
                if (ward != null) {
                  availableBeds = _beds
                      .where(
                        (b) =>
                            b['ward_type'] == ward &&
                            b['status'] == 'Available',
                      )
                      .map((b) => b['bed_number'].toString())
                      .toList();
                } else {
                  availableBeds = [];
                }
              });
            }

            bool isDirty() {
              return selectedPatientId != null ||
                  selectedDoctorName != null ||
                  selectedWardType != null ||
                  selectedBedNumber != null ||
                  reasonController.text.trim().isNotEmpty ||
                  selectedNurseName != null;
            }

            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, result) {
                if (didPop) return;
                DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: isDirty());
              },
              child: AlertDialog(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                title: const Text(
                  'Admit Patient to IPD',
                  style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: 480,
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text.rich(
                            TextSpan(
                              text: 'Select Patient',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
                              ),
                              children: [
                                TextSpan(
                                  text: ' *',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        CustomDropdownSearch(
                          label: '',
                          hint: 'Select Patient',
                          value: selectedPatientId?.toString(),
                          dropdownMap: {
                            for (var p in _patients)
                              p.id.toString():
                                  '${p.name} (${p.patientId ?? p.id})',
                          },
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return 'Please select a patient';
                            }
                            final pid = int.tryParse(val);
                            final existing = _admissions.firstWhere(
                              (a) =>
                                  (a['status'] == 'Admitted' ||
                                      a['status'] == 'Pending Allocation') &&
                                  a['patient_id']?.toString() ==
                                      pid?.toString(),
                              orElse: () => {},
                            );
                            if (existing.isNotEmpty) {
                              final bedInfo = existing['bed_number'] != null
                                  ? 'Bed ${existing['bed_number']} in '
                                  : '';
                              return 'Patient already has an active admission (${bedInfo}${existing['ward_type']} Ward).';
                            }
                            return null;
                          },
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(
                                () => selectedPatientId = int.tryParse(val),
                              );
                            }
                          },
                        ),
                        if (hasActiveBed) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.dangerColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppTheme.dangerColor.withOpacity(0.4),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  size: 18,
                                  color: AppTheme.dangerColor,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'This patient is currently admitted to Bed ${activeAdmission['bed_number']} (${activeAdmission['ward_type']} Ward). A patient cannot be admitted to multiple beds simultaneously.',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.dangerColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text.rich(
                            TextSpan(
                              text: 'Treating Doctor',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
                              ),
                              children: [
                                TextSpan(
                                  text: ' *',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        CustomDropdownSearch(
                          label: '',
                          hint: 'Select Treating Doctor',
                          value: selectedDoctorName,
                          dropdownItems: _doctors
                              .map((d) => d.fullname)
                              .toList(),
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return 'Please select a treating doctor';
                            }
                            return null;
                          },
                          onChanged: (val) =>
                              setDialogState(() => selectedDoctorName = val),
                        ),
                        const SizedBox(height: 16),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text.rich(
                            TextSpan(
                              text: 'Ward Type',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
                              ),
                              children: [
                                TextSpan(
                                  text: ' *',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        CustomDropdownSearch(
                          label: '',
                          hint: 'Select Ward Type',
                          value: selectedWardType,
                          dropdownItems: const [
                            'General',
                            'Semi-Private',
                            'Private',
                            'ICU',
                          ],
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return 'Please select a ward type';
                            }
                            return null;
                          },
                          onChanged: updateBedsForWard,
                        ),
                        const SizedBox(height: 16),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text.rich(
                            TextSpan(
                              text: 'Select Available Bed',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
                              ),
                              children: [
                                TextSpan(
                                  text: ' *',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        CustomDropdownSearch(
                          label: 'Available Beds',
                          hint: (selectedWardType != null && availableBeds.isEmpty)
                              ? 'No beds available in the selected ward.'
                              : 'Select Available Bed',
                          value: selectedBedNumber,
                          emptyMessage: (selectedWardType != null && availableBeds.isEmpty)
                              ? 'No beds available in the selected ward.'
                              : (selectedWardType == null ? 'Please select a ward first' : 'No beds available in the selected ward.'),
                          dropdownItems: availableBeds,
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return 'Please select an available bed';
                            }
                            return null;
                          },
                          onChanged: (val) =>
                              setDialogState(() => selectedBedNumber = val),
                        ),
                        const SizedBox(height: 16),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Reason for Admission',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: reasonController,
                          maxLines: 2,
                          decoration: InputDecoration(
                            hintText: 'Reason for Admission',
                            hintStyle: const TextStyle(
                              color: Color(0xFFCBD5E0),
                              fontSize: 11,
                            ),
                            filled: true,
                            fillColor: AppTheme.backgroundColor,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: AppTheme.primaryColor,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 16,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Assign to Nurse (Optional)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          value: selectedNurseName,
                          items: _nurses.map((n) {
                            final dept = n['department'] ?? 'General';
                            return DropdownMenuItem<String>(
                              value: n['name'].toString(),
                              child: Text("${n['name']} ($dept)"),
                            );
                          }).toList(),
                          onChanged: (v) =>
                              setDialogState(() => selectedNurseName = v),
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 16,
                            ),
                            hintText: 'Select nurse to assign',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                OutlinedButton(
                  onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: isDirty()),
                  style: AppTheme.cancelButton,
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: hasActiveBed
                      ? null
                      : () async {
                    if (!formKey.currentState!.validate()) {
                      return;
                    }

                    try {
                      final reason = selectedNurseName != null
                          ? '[Assigned Nurse: $selectedNurseName] ${reasonController.text.trim()}'
                          : reasonController.text.trim();
                      await _ipdController.createAdmission({
                        'patient_id': selectedPatientId,
                        'doctor_name': selectedDoctorName,
                        'bed_number': selectedBedNumber,
                        'ward_type': selectedWardType,
                        'reason_for_admission': reason,
                      });
                      Navigator.pop(context);
                      _loadData();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Patient Admitted Successfully!'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Error: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.dangerColor,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(120, 48),
                  ),
                  child: const Text('Confirm Admission'),
                ),
              ],
            ),
          );
        },
      );
    },
  );
  }

  void _showDischargeDialog(Map<String, dynamic> admission) {
    final TextEditingController summaryController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        bool isDirty() => summaryController.text.trim().isNotEmpty;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: isDirty());
          },
          child: AlertDialog(
            title: Text(
              'Discharge Patient: ${admission['patient_name']}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            content: SizedBox(
              width: 450,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bed Number: ${admission['bed_number']} (${admission['ward_type']})',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: summaryController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Discharge Summary / Patient Advice',
                      hintText:
                          'Describe patient condition, prescribed medications on discharge, and review date...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: isDirty()),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (summaryController.text.trim().isEmpty) {
                    AppNotification.showError(
                      context,
                      'Discharge summary is required',
                      atTop: true,
                    );
                    return;
                  }

                  try {
                    await _ipdController.dischargePatient(
                      admission['id'],
                      summaryController.text.trim(),
                    );
                    Navigator.pop(context);
                    _loadData();
                    AppNotification.showSuccess(
                      context,
                      'Patient Discharged Successfully!',
                      atTop: true,
                    );
                  } catch (e) {
                    AppNotification.showError(
                      context,
                      'Error: $e',
                      atTop: true,
                    );
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text(
                  'Confirm Discharge',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showDischargeSummaryView(Map<String, dynamic> admission) {
    final admitDate = DateFormat(
      'dd/MM/yyyy HH:mm',
    ).format(DateTime.parse(admission['admission_date']).toLocal());
    final dischargeDate = DateFormat(
      'dd/MM/yyyy HH:mm',
    ).format(DateTime.parse(admission['discharge_date']).toLocal());

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.receipt_long, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr('discharge_summary_card', fallback: 'Discharge Summary Card'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSummaryLabel(context.tr('patient_name_label', fallback: 'Patient Name'), admission['patient_name'] ?? 'N/A'),
                  _buildSummaryLabel(
                    context.tr('gender_age_label', fallback: 'Gender / Age'),
                    '${admission['patient_gender'] ?? '--'} / ${admission['patient_age'] ?? '--'} ${context.tr('years_abbr', fallback: 'yrs')}',
                  ),
                  _buildSummaryLabel(
                    context.tr('treating_doctor_label', fallback: 'Treating Doctor'),
                    admission['doctor_name'] ?? 'N/A',
                  ),
                  _buildSummaryLabel(
                    context.tr('bed_number_label', fallback: 'Bed Number'),
                    '${admission['bed_number']} (${admission['ward_type']})',
                  ),
                  _buildSummaryLabel(context.tr('admission_date_label', fallback: 'Admission Date'), admitDate),
                  _buildSummaryLabel(context.tr('discharge_date_label', fallback: 'Discharge Date'), dischargeDate),
                  const Divider(height: 24),
                  Text(
                    context.tr('discharge_advice_summary_label', fallback: 'Discharge Advice & Summary:'),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Text(
                      admission['discharge_summary'] ?? context.tr('no_summary_recorded', fallback: 'No summary recorded.'),
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.tr('close', fallback: 'Close')),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSummaryLabel(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: widget.isMobile ? 105 : 140,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: AppTheme.textSecondaryColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Doctor Discharge Dialog (Step 9: structured fields) ─────────────────
  void _showDoctorDischargeDialog(Map<String, dynamic> admission) {
    final finalDiagnosisController = TextEditingController();
    final treatmentSummaryController = TextEditingController();
    final medicationPlanController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          bool isDirty() {
            return finalDiagnosisController.text.trim().isNotEmpty ||
                treatmentSummaryController.text.trim().isNotEmpty ||
                medicationPlanController.text.trim().isNotEmpty;
          }

          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, result) {
              if (didPop) return;
              DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: isDirty());
            },
            child: AlertDialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.assignment_turned_in_outlined,
                    color: Colors.red,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Initiate Discharge',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        admission['patient_name'] ?? '',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 520,
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _infoRow(
                        'Ward / Bed',
                        '${admission['ward_type']} / ${admission['bed_number']}',
                      ),
                      _infoRow(
                        'Admitted',
                        DateFormat('dd/MM/yyyy').format(
                          DateTime.parse(admission['admission_date']).toLocal(),
                        ),
                      ),
                      const Divider(height: 20),
                      _sectionLabel('Discharge Details'),
                      const SizedBox(height: 12),
                      const Text.rich(
                        TextSpan(
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          children: [
                            TextSpan(text: 'Final Diagnosis '),
                            TextSpan(
                              text: '*',
                              style: TextStyle(color: Colors.red),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: finalDiagnosisController,
                        maxLines: 2,
                        maxLength: 255,
                        decoration: const InputDecoration(
                          hintText: 'Enter final diagnosis',
                          isDense: true,
                          border: OutlineInputBorder(),
                          counterText: '',
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Please enter final diagnosis';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Treatment Summary',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: treatmentSummaryController,
                        maxLines: 3,
                        maxLength: 255,
                        decoration: const InputDecoration(
                          hintText: 'Enter treatment summary',
                          isDense: true,
                          border: OutlineInputBorder(),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Medication Plan on Discharge',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: medicationPlanController,
                        maxLines: 3,
                        maxLength: 255,
                        decoration: const InputDecoration(
                          hintText: 'Enter medication plan',
                          isDense: true,
                          border: OutlineInputBorder(),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.auto_awesome_outlined,
                              color: Colors.green.shade700,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'A discharge summary card will be auto-generated from the details above.',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              OutlinedButton(
                onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: isDirty()),
                style: AppTheme.cancelButton,
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  try {
                    await _ipdController.dischargePatient(
                      admission['id'],
                      '',
                      finalDiagnosis: finalDiagnosisController.text.trim(),
                      treatmentSummary: treatmentSummaryController.text.trim(),
                      medicationPlan: medicationPlanController.text.trim(),
                    );
                    if (!context.mounted) return;
                    Navigator.pop(context);
                    _loadData();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Patient discharged. Summary card generated.',
                        ),
                        backgroundColor: Colors.green,
                      ),
                    );
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Error: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
                icon: const Icon(
                  Icons.check_circle_outline,
                  size: 16,
                  color: Colors.white,
                ),
                label: const Text(
                  'Confirm Discharge',
                  style: TextStyle(color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  minimumSize: const Size(120, 48),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
  }

  Widget _buildShiftHandoversTab() {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (_handoversList.isEmpty) {
      return _buildEmptyState(
        'No shift handovers recorded.',
        Icons.swap_horiz_outlined,
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(widget.isMobile ? 16 : 24),
      itemCount: _handoversList.length,
      itemBuilder: (context, index) {
        final h = _handoversList[index];
        final bool isPending = h['status'] == 'Pending';
        final bool isMyHandover = user != null && (h['incoming_nurse_id'] == null || h['incoming_nurse_id']?.toString() == user.id.toString());
        
        final DateTime handoverTime = DateTime.parse(h['handover_time']).toLocal();
        final String formattedTime = DateFormat('dd/MM/yyyy hh:mm a').format(handoverTime);

        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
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
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${h['ward_type'] ?? 'General'} Ward · ${h['shift_name'] ?? 'Shift'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.primaryColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isPending ? Colors.amber.shade50 : Colors.green.shade50,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: isPending ? Colors.amber.shade200 : Colors.green.shade200),
                      ),
                      child: Text(
                        h['status'] ?? 'Unknown',
                        style: TextStyle(
                          color: isPending ? Colors.amber.shade800 : Colors.green.shade800,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Outgoing Nurse',
                            style: TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            h['outgoing_nurse_name'] ?? 'Unassigned',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_rounded, color: Colors.grey, size: 16),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Incoming Nurse',
                            style: TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            h['incoming_nurse_name'] ?? 'Unassigned',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Handover Time: $formattedTime',
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                ),
                if (h['handover_notes'] != null && h['handover_notes'].toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Text(
                      'Notes: ${h['handover_notes']}',
                      style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                    ),
                  ),
                ],
                if (isPending && isMyHandover) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      onPressed: () => _showAcknowledgeHandoverDialog(h),
                      icon: const Icon(Icons.check, size: 16, color: Colors.white),
                      label: const Text('Acknowledge & Sign-in', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber.shade700,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAcknowledgeHandoverDialog(Map<String, dynamic> handover) async {
    final notesController = TextEditingController();
    return showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Acknowledge Handover - ${handover['ward_type'] ?? 'General'}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Incoming shift from ${handover['outgoing_nurse_name'] ?? 'Unassigned'} for ${handover['shift_name'] ?? 'Shift'}.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              const Text(
                'Handover Notes / Comments (Optional):',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Enter any observations or handoff status notes...',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
              onPressed: () async {
                try {
                  await _nurseShiftController.acknowledgeHandover(
                    handover['id'],
                    notes: notesController.text.trim().isEmpty ? null : notesController.text.trim(),
                  );
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  _loadData();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Handover acknowledged successfully'),
                      backgroundColor: Colors.green,
                    ),
                  );
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              child: const Text('Acknowledge', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAuditTrailTab() {
    if (_auditTrailList.isEmpty) {
      return _buildEmptyState(
        'No audit logs available.',
        Icons.list_alt_outlined,
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(widget.isMobile ? 16 : 24),
      itemCount: _auditTrailList.length,
      itemBuilder: (context, index) {
        final log = _auditTrailList[index];
        final eventType = log['event_type'] ?? '';
        final DateTime eventAt = DateTime.parse(log['event_at']).toLocal();
        final String formattedTime = DateFormat('dd/MM/yyyy hh:mm a').format(eventAt);

        IconData icon;
        Color color;
        String title;

        switch (eventType) {
          case 'allocated':
            icon = Icons.assignment_ind_outlined;
            color = Colors.blue;
            title = 'Shift Allocated';
            break;
          case 'weekly_roster_saved':
            icon = Icons.calendar_today_outlined;
            color = Colors.teal;
            title = 'Weekly Shift Allocated';
            break;
          case 'handover_generated':
            icon = Icons.swap_horiz;
            color = Colors.amber;
            title = 'Handover Auto-Generated';
            break;
          case 'handover_completed':
            icon = Icons.check_circle_outline;
            color = Colors.green;
            title = 'Handover Completed';
            break;
          default:
            icon = Icons.info_outline;
            color = Colors.grey;
            title = eventType;
        }

        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              backgroundColor: color.withOpacity(0.1),
              child: Icon(icon, color: color),
            ),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text(
                  'Nurse: ${log['nurse_name'] ?? 'Unknown'} • Ward: ${log['ward_type'] ?? 'Unknown'} • Shift: ${log['shift_name'] ?? 'Unknown'}',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  'Timestamp: $formattedTime',
                  style: const TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
